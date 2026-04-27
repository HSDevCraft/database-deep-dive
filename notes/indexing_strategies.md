# Indexing Strategies

> Indexes are the single biggest performance lever in a relational database. Know them deeply.

---

## 1. How B-Tree Indexes Work

The default index type in PostgreSQL and MySQL. A balanced tree structure:

```
                     [50]
                    /    \
               [25]        [75]
              /    \      /    \
           [10]  [35]  [60]  [90]
           / \   / \   / \   / \
          ...  ...  ...  ...  ...
          (leaf nodes → point to actual heap rows)
```

**Lookup:** O(log n) — traverse from root to leaf  
**Range scan:** O(log n + k) — find start, scan leaves sequentially  
**Insert/Delete:** O(log n) — rebalance the tree

```sql
-- B-Tree is the default (no need to specify)
CREATE INDEX idx_employees_salary ON employees(salary);

-- Supports: =, <, >, <=, >=, BETWEEN, IN, LIKE 'prefix%', ORDER BY, GROUP BY
-- Does NOT support: LIKE '%suffix', function calls (unless functional index), full-text
```

---

## 2. Index Types

### Hash Index

```sql
-- Optimized for equality only (=)
CREATE INDEX idx_users_email_hash ON users USING HASH(email);

-- Faster than B-Tree for = on high-cardinality columns
-- Does NOT support: <, >, BETWEEN, ORDER BY, LIKE
-- Use when: looking up by exact key millions of times per second
```

### GIN Index — Full-Text and Arrays

```sql
-- Full-text search
CREATE INDEX idx_products_search ON products USING GIN(to_tsvector('english', description));
SELECT * FROM products WHERE to_tsvector('english', description) @@ to_tsquery('laptop');

-- Array containment
CREATE INDEX idx_posts_tags ON posts USING GIN(tags);
SELECT * FROM posts WHERE tags @> '{postgresql, database}';

-- JSONB containment
CREATE INDEX idx_events_payload ON events USING GIN(payload jsonb_path_ops);
SELECT * FROM events WHERE payload @> '{"type": "click"}';
```

### GiST Index — Geometric and Range

```sql
-- Geometric data (points, polygons)
CREATE INDEX idx_locations_point ON locations USING GIST(coordinates);
SELECT * FROM locations WHERE coordinates <@ circle '((0,0), 10)';

-- Range types
CREATE INDEX idx_bookings_period ON bookings USING GIST(stay_period);
SELECT * FROM bookings WHERE stay_period && '[2024-06-01, 2024-06-07)';
```

### BRIN Index — Block Range, for Monotonic Data

```sql
-- Very small index for naturally-ordered data (timestamps, sequential IDs)
-- Each entry covers a RANGE of physical disk blocks
CREATE INDEX idx_orders_date_brin ON orders USING BRIN(order_date);

-- Pros:  Tiny storage (1000x smaller than B-Tree)
-- Cons:  Only useful if data is physically stored in order (sequential inserts)
-- Use:   Time-series tables, append-only logs
```

---

## 3. Composite Indexes — Column Order Matters

```sql
-- Composite index on (department_id, salary)
CREATE INDEX idx_emp_dept_salary ON employees(department_id, salary);

-- This index CAN be used for:
WHERE department_id = 3                             -- uses prefix ✓
WHERE department_id = 3 AND salary > 80000         -- uses both columns ✓
WHERE department_id IN (1, 2) AND salary > 80000   -- uses both ✓
ORDER BY department_id, salary                      -- covers sort ✓

-- This index CANNOT be used for:
WHERE salary > 80000                                -- no leading column ✗
ORDER BY salary, department_id                      -- wrong order ✗
```

### Index Column Order Rules

1. **Equality predicates first:** Columns used with `=` before columns used with `<`, `>`, `BETWEEN`
2. **Most selective first:** Among equality columns, put the most selective (highest cardinality) first
3. **ORDER BY last:** If sorting matters, add sort columns at the end

```sql
-- Query: WHERE status = 'active' AND salary > 80000 ORDER BY hire_date
-- Correct composite index order:
CREATE INDEX idx_emp_optimal ON employees(status, salary, hire_date);
--            (equality first) (range next) (sort last)
```

---

## 4. Partial Indexes

Index only a subset of rows:

```sql
-- Index only active employees (smaller, faster)
CREATE INDEX idx_active_emp_salary ON employees(salary)
WHERE status = 'active';

-- Query MUST include the WHERE clause for the planner to use this index
SELECT * FROM employees WHERE status = 'active' AND salary > 80000;  -- uses index ✓
SELECT * FROM employees WHERE salary > 80000;                          -- does NOT use ✗

-- Index only recent orders (last 90 days)
CREATE INDEX idx_recent_orders ON orders(customer_id, order_date)
WHERE order_date >= CURRENT_DATE - INTERVAL '90 days';

-- Index for unique non-null emails only
CREATE UNIQUE INDEX idx_unique_email ON users(email)
WHERE email IS NOT NULL;
```

---

## 5. Functional / Expression Indexes

```sql
-- Query uses LOWER(email) — the index on email(raw) won't help
SELECT * FROM users WHERE LOWER(email) = 'alice@co.com';

-- Create a functional index that matches the expression
CREATE INDEX idx_users_email_lower ON users(LOWER(email));
-- Now the query uses the index ✓

-- Functional index for date truncation
CREATE INDEX idx_orders_month ON orders(DATE_TRUNC('month', order_date));
SELECT * FROM orders WHERE DATE_TRUNC('month', order_date) = '2024-01-01';

-- Functional index on JSONB field
CREATE INDEX idx_events_user ON events((payload->>'user_id'));
SELECT * FROM events WHERE payload->>'user_id' = 'U123';
```

---

## 6. Covering Indexes (Index Only Scan)

Include all columns needed by the query so PostgreSQL never touches the heap:

```sql
-- Query: get names and salaries of employees in dept 3
SELECT first_name, salary FROM employees WHERE department_id = 3;

-- Index without covering: uses index to find rows, then heap-fetches each row
CREATE INDEX idx_emp_dept ON employees(department_id);

-- Covering index: all needed columns in the index — no heap fetch
CREATE INDEX idx_emp_dept_covering ON employees(department_id)
INCLUDE (first_name, salary);

-- EXPLAIN shows "Index Only Scan" (fastest possible read path)
EXPLAIN SELECT first_name, salary FROM employees WHERE department_id = 3;
-- Index Only Scan using idx_emp_dept_covering
```

---

## 7. Index Selectivity and Cardinality

**Selectivity** = fraction of rows an index eliminates

```
High selectivity (good for indexing):
  email → 1 unique value per row → eliminates 99.9999% of rows
  user_id → same, excellent index candidate

Low selectivity (bad for indexing):
  status IN ('active', 'inactive') → only 2 values → eliminates only 50%
  boolean column → index rarely used (full scan often faster)
  country → 195 values, but US = 80% → low selectivity for US queries
```

```sql
-- Check selectivity of a column
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT department_id) AS unique_values,
    ROUND(100.0 * COUNT(DISTINCT department_id) / COUNT(*), 2) AS selectivity_pct
FROM employees;
```

**Rule:** Index columns with > 5% selectivity. For `WHERE status = 'active'` (95% of rows = 'active'), don't index `status` alone — the planner will prefer a seq scan.

---

## 8. Index Bloat and Maintenance

```sql
-- Indexes accumulate dead tuples (from UPDATEs and DELETEs) → bloat
-- VACUUM reclaims space; REINDEX rebuilds from scratch

-- Check index bloat
SELECT
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE relname = 'orders'
ORDER BY pg_relation_size(indexrelid) DESC;

-- Rebuild a bloated index without locking (PostgreSQL 12+)
REINDEX INDEX CONCURRENTLY idx_orders_customer_id;

-- Regular maintenance
VACUUM ANALYZE orders;   -- reclaim dead tuples and update statistics

-- Find unused indexes (candidates for removal)
SELECT relname, indexname, idx_scan AS times_used
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
  AND idx_scan < 100          -- rarely or never used
ORDER BY idx_scan ASC;
```

---

## 9. When NOT to Index

Adding too many indexes hurts write performance:

```sql
-- Every index must be updated on INSERT, UPDATE, DELETE
-- Table with 10 indexes: each INSERT updates 10 index structures!

-- Don't index:
-- ✗ Small tables (< 1000 rows) → seq scan is faster
-- ✗ Very low cardinality columns (boolean, gender) → used alone
-- ✗ Columns never used in WHERE, JOIN, ORDER BY
-- ✗ Write-heavy tables with low read rate (logs, events) → consider BRIN
-- ✗ Volatile computed expressions that change every row update

-- Index audit: if idx_scan = 0 after weeks in production → drop it
DROP INDEX CONCURRENTLY idx_never_used_column;
```

---

## 10. Index Strategy Decision Tree

```
Need to speed up a query?
│
├─► Is it on a large table? (> 100K rows)
│       NO → seq scan is probably fine, don't add indexes yet
│       YES → continue
│
├─► What predicate type?
│       = only          → B-Tree or Hash
│       range (<, >)    → B-Tree
│       full-text       → GIN
│       array/JSONB     → GIN
│       geospatial      → GiST
│       sequential data → BRIN
│
├─► Multiple filter columns?
│       YES → composite index (equality first, range second, sort last)
│       NO  → single-column index
│
├─► Query fetches few columns?
│       YES → consider covering index (INCLUDE clause)
│       NO  → standard index
│
└─► Does filter apply to a subset of rows?
        YES → partial index (WHERE clause on index)
        NO  → standard index
```

---

## Interview Insights

- **"What index would you add?"** — always think about the query: what's in WHERE, JOIN, ORDER BY? Walk through the decision tree
- **Index on FK is almost always correct** — FK columns in `JOIN` and `WHERE` without an index = nested loop with seq scan
- **Composite index vs two separate indexes** — composite is better when queries filter on both columns together; separate indexes allow bitmap OR for queries that use only one at a time
- **REINDEX CONCURRENTLY** is the production-safe way to rebuild; plain `REINDEX` locks the table
- **Covering index = INCLUDE columns** don't affect the sort order of the index; they're stored in the leaf nodes but can't be used for filtering or sorting
- **Never drop an index in production without checking `idx_scan`** — it might be used heavily by a query you haven't seen yet
