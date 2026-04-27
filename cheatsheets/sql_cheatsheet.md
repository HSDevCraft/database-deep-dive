# SQL Cheatsheet — Quick Reference

> Everything you need in one page. Pin this. Review before every interview.

---

## Execution Order (Memorize This)

```
1. FROM / JOIN     →  identify source tables
2. WHERE           →  filter rows
3. GROUP BY        →  form groups
4. HAVING          →  filter groups
5. SELECT          →  compute output columns
6. DISTINCT        →  remove duplicates
7. ORDER BY        →  sort results
8. LIMIT / OFFSET  →  paginate
```

**Critical implication:** You CANNOT reference a SELECT alias in WHERE (alias doesn't exist yet). You CAN reference it in ORDER BY.

---

## Core Syntax

```sql
SELECT col1, col2, expr AS alias
FROM   table1 t1
JOIN   table2 t2 ON t1.id = t2.fk_id
WHERE  condition
GROUP BY col1, col2
HAVING agg_condition
ORDER BY col1 ASC, col2 DESC NULLS LAST
LIMIT  n OFFSET m;
```

---

## Joins

| Type | Returns |
|------|---------|
| `INNER JOIN` | Only matching rows from both tables |
| `LEFT JOIN` | All rows from left + matched right (NULL if no match) |
| `RIGHT JOIN` | All rows from right + matched left (NULL if no match) |
| `FULL OUTER JOIN` | All rows from both (NULL where no match) |
| `CROSS JOIN` | Every combination (n × m rows) |
| `SELF JOIN` | Table joined to itself (hierarchies, pairs) |

**Anti-join pattern (find unmatched rows):**
```sql
SELECT * FROM A LEFT JOIN B ON A.id = B.a_id WHERE B.a_id IS NULL;
```

**NOT IN null trap:** `WHERE id NOT IN (SELECT id FROM t WHERE id IS NOT NULL)` — always add IS NOT NULL filter or use NOT EXISTS.

---

## Aggregates

| Function | NULL behavior |
|----------|--------------|
| `COUNT(*)` | Counts all rows |
| `COUNT(col)` | Ignores NULLs |
| `COUNT(DISTINCT col)` | Unique non-NULLs |
| `SUM(col)` | Ignores NULLs |
| `AVG(col)` | Ignores NULLs (denominator = non-NULL count) |
| `MAX(col)` / `MIN(col)` | Ignores NULLs |
| `STRING_AGG(col, ',')` | Concatenate strings |
| `ARRAY_AGG(col)` | Aggregate into array (PostgreSQL) |

**Conditional aggregation:**
```sql
COUNT(CASE WHEN status='active' THEN 1 END)   AS active_count
SUM(CASE WHEN status='active' THEN amount END) AS active_revenue
-- PostgreSQL shorthand:
COUNT(*) FILTER (WHERE status = 'active')
```

---

## Window Functions

```sql
function() OVER (
    [PARTITION BY col]      -- group rows (like GROUP BY but keeps all rows)
    [ORDER BY col]          -- row order within partition
    [ROWS BETWEEN ...]      -- frame (default: UNBOUNDED PRECEDING to CURRENT ROW)
)
```

| Function | Use |
|----------|-----|
| `ROW_NUMBER()` | Unique sequential rank (no ties) |
| `RANK()` | Rank with gaps on ties (1,1,3) |
| `DENSE_RANK()` | Rank without gaps (1,1,2) |
| `NTILE(n)` | Divide into n equal buckets |
| `LAG(col, n, default)` | Value n rows before current |
| `LEAD(col, n, default)` | Value n rows after current |
| `FIRST_VALUE(col)` | First value in window |
| `LAST_VALUE(col)` | Last value in window (watch frame!) |
| `SUM() OVER (ORDER BY ...)` | Running total |
| `AVG() OVER (ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)` | 7-row moving avg |
| `PERCENT_RANK()` | 0 to 1 percentile |
| `CUME_DIST()` | Cumulative distribution fraction |

**Top-N per group:**
```sql
SELECT * FROM (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY dept ORDER BY salary DESC) AS rn
    FROM employees
) t WHERE rn <= 3;
```

---

## CTEs

```sql
WITH cte1 AS (
    SELECT ...
),
cte2 AS (
    SELECT ... FROM cte1 ...
)
SELECT * FROM cte2;
```

**Recursive CTE:**
```sql
WITH RECURSIVE tree AS (
    SELECT id, name, parent_id, 0 AS depth FROM nodes WHERE parent_id IS NULL  -- anchor
    UNION ALL
    SELECT n.id, n.name, n.parent_id, t.depth + 1 FROM nodes n JOIN tree t ON n.parent_id = t.id
)
SELECT * FROM tree ORDER BY depth;
```

---

## NULL Handling

```sql
COALESCE(a, b, c)     -- first non-null value
NULLIF(x, y)          -- NULL if x=y, else x (use for division: NULLIF(count,0))
IS NULL / IS NOT NULL -- NEVER use = NULL
col IS DISTINCT FROM other_col  -- NULL-safe comparison (PostgreSQL)
```

---

## String Functions

```sql
UPPER(s), LOWER(s)                   -- case conversion
LENGTH(s) / CHAR_LENGTH(s)           -- character count
TRIM(s), LTRIM(s), RTRIM(s)         -- remove whitespace
SUBSTRING(s, start, len)             -- extract substring
POSITION('x' IN s) / CHARINDEX()    -- find position
REPLACE(s, 'old', 'new')            -- replace all occurrences
CONCAT(a, b) / a || b               -- concatenation
LEFT(s, n) / RIGHT(s, n)            -- first/last n chars
LPAD(s, n, 'x') / RPAD(s, n, 'x')  -- pad to length n
SPLIT_PART(s, delimiter, n)         -- PostgreSQL: split and get nth part
REGEXP_REPLACE(s, pattern, replace) -- regex replacement
```

---

## Date / Time Functions

```sql
CURRENT_DATE / CURRENT_TIMESTAMP / NOW()
DATE_TRUNC('month', ts)             -- truncate to month start
EXTRACT(YEAR FROM ts)               -- extract year
DATE_PART('dow', ts)                -- day of week (0=Sunday)
AGE(ts1, ts2)                       -- interval between two timestamps
ts + INTERVAL '7 days'              -- date arithmetic
TO_CHAR(ts, 'YYYY-MM-DD')          -- format as string
TO_DATE('2024-01-01', 'YYYY-MM-DD')-- parse string to date
GENERATE_SERIES(start, end, step)   -- PostgreSQL: generate sequences
```

---

## SET Operations

```sql
SELECT ... UNION     SELECT ...  -- all unique rows from both
SELECT ... UNION ALL SELECT ...  -- all rows including duplicates (faster)
SELECT ... INTERSECT SELECT ...  -- rows in both
SELECT ... EXCEPT    SELECT ...  -- rows in first but not second
-- (MySQL: MINUS instead of EXCEPT)
```

---

## Subquery Types

| Type | Returns | Usage |
|------|---------|-------|
| Scalar | Single value | `WHERE salary > (SELECT AVG(salary) FROM ...)` |
| Row | Single row | `WHERE (a,b) = (SELECT a,b FROM ...)` |
| Table | Multiple rows | `FROM (SELECT ...) AS alias` |
| Correlated | Depends on outer | `WHERE salary > (SELECT AVG(salary) FROM ... WHERE dept = e.dept)` |

---

## Common Patterns

```sql
-- Second highest salary
SELECT MAX(salary) FROM employees WHERE salary < (SELECT MAX(salary) FROM employees);

-- Customers who never ordered
SELECT c.* FROM customers c LEFT JOIN orders o ON c.id = o.customer_id WHERE o.id IS NULL;

-- Running total
SELECT date, SUM(amount) OVER (ORDER BY date) AS running_total FROM sales;

-- Month-over-month change
SELECT month, revenue, revenue - LAG(revenue) OVER (ORDER BY month) AS delta FROM monthly;

-- Gap detection
SELECT id+1 AS gap_start, next_id-1 AS gap_end
FROM (SELECT id, LEAD(id) OVER (ORDER BY id) AS next_id FROM t) t
WHERE next_id > id+1;

-- Deduplicate (keep latest)
DELETE FROM t WHERE id NOT IN (SELECT MAX(id) FROM t GROUP BY email);

-- Pivot: rows to columns
SELECT
  SUM(CASE WHEN month=1 THEN revenue END) AS jan,
  SUM(CASE WHEN month=2 THEN revenue END) AS feb
FROM sales GROUP BY year;
```

---

## DDL Quick Reference

```sql
CREATE TABLE t (id SERIAL PRIMARY KEY, name VARCHAR(100) NOT NULL UNIQUE, created_at TIMESTAMP DEFAULT NOW());
ALTER TABLE t ADD COLUMN col VARCHAR(50);
ALTER TABLE t DROP COLUMN col;
ALTER TABLE t ADD CONSTRAINT fk FOREIGN KEY (dept_id) REFERENCES departments(id) ON DELETE CASCADE;
CREATE INDEX CONCURRENTLY idx ON t(col);
DROP INDEX CONCURRENTLY idx;
TRUNCATE TABLE t;          -- fast delete all rows (not logged per-row)
DROP TABLE IF EXISTS t;
```

---

## Isolation Levels

| Level | Dirty Read | Non-repeatable | Phantom |
|-------|-----------|---------------|---------|
| READ UNCOMMITTED | ✗ | ✗ | ✗ |
| READ COMMITTED | ✓ | ✗ | ✗ |
| REPEATABLE READ | ✓ | ✓ | ✓ (pg) |
| SERIALIZABLE | ✓ | ✓ | ✓ |

```sql
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN; ... COMMIT; / ROLLBACK;
SELECT ... FOR UPDATE;          -- exclusive row lock
SELECT ... FOR SHARE;           -- shared row lock
SELECT ... FOR UPDATE NOWAIT;   -- fail immediately if locked
SELECT ... FOR UPDATE SKIP LOCKED; -- skip locked rows (job queues)
```

---

## Performance Quick Wins

```sql
-- Check plan
EXPLAIN (ANALYZE, BUFFERS) SELECT ...;

-- Add index on FK / WHERE / ORDER BY column
CREATE INDEX CONCURRENTLY idx ON t(col);

-- Covering index (Index Only Scan)
CREATE INDEX idx ON t(filter_col) INCLUDE (projected_col1, projected_col2);

-- Update statistics
ANALYZE tablename;

-- Find slow queries
SELECT query, mean_exec_time FROM pg_stat_statements ORDER BY mean_exec_time DESC LIMIT 10;

-- Find unused indexes
SELECT indexname, idx_scan FROM pg_stat_user_indexes WHERE relname='t' AND idx_scan=0;
```
