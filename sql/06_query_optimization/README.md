# Module 06 — Query Optimization

> Know how the database engine executes your query. Optimize like a senior engineer.

---

## Learning Objectives

- Read and interpret EXPLAIN / EXPLAIN ANALYZE output
- Understand how indexes work and when they help vs hurt
- Rewrite slow queries using proven optimization techniques
- Discuss trade-offs in an interview like a DBA

---

## 🎯 Interviewer Lens

"Optimize this query" is a senior-level question that tests:
1. Do you understand the query planner?
2. Can you spot missing indexes, full table scans, and N+1 patterns?
3. Do you know that more indexes is not always better?
4. Can you reason about trade-offs (write performance vs read performance)?

---

## 1. How the Query Planner Works

The PostgreSQL planner follows these steps:
1. Parse the SQL into a query tree
2. Rewrite (apply rules, views)
3. Plan: estimate costs for multiple execution paths
4. Execute the cheapest plan

**Cost model:** `total_cost = startup_cost + (rows_to_process × cost_per_row)`  
The planner uses table statistics (from `ANALYZE`) to estimate row counts.

---

## 2. EXPLAIN and EXPLAIN ANALYZE

```sql
-- EXPLAIN: shows the PLAN without running the query
EXPLAIN
SELECT * FROM employees WHERE department_id = 3;

-- EXPLAIN ANALYZE: runs the query AND shows actual vs estimated times
EXPLAIN ANALYZE
SELECT e.first_name, d.department_name
FROM employees e
JOIN departments d ON e.department_id = d.department_id
WHERE e.salary > 80000;

-- Full output with buffers (shows cache hits/misses)
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT ...;
```

### Reading EXPLAIN Output

```
Seq Scan on employees  (cost=0.00..1.14 rows=14 width=112) (actual time=0.010..0.015 rows=14)
   Filter: (salary > 80000::numeric)
   Rows Removed by Filter: 8
 Planning Time: 0.150 ms
 Execution Time: 0.038 ms
```

| Term | Meaning |
|------|---------|
| `Seq Scan` | Full table scan — reads every row |
| `Index Scan` | Uses index, then fetches heap rows |
| `Index Only Scan` | Uses index alone (covering index) |
| `Bitmap Heap Scan` | Uses index bitmap for bulk row fetch |
| `Hash Join` | Builds hash table for one side, probes with other |
| `Nested Loop` | For each row in outer, scan inner (good for small tables) |
| `Merge Join` | Joins two sorted inputs (fast when both sides sorted) |
| `cost=X..Y` | X = startup cost, Y = total cost (in arbitrary planner units) |
| `rows=N` | Estimated rows; compare to `actual rows=` |
| `width=N` | Estimated bytes per row |

---

## 3. Indexes — Types and When to Use

### B-Tree Index (Default)

```sql
-- Create a B-Tree index (handles =, <, >, BETWEEN, LIKE 'prefix%')
CREATE INDEX idx_employees_salary ON employees(salary);
CREATE INDEX idx_employees_dept   ON employees(department_id);

-- Composite index — order matters: (a, b) helps queries filtering on a, or a+b, NOT b alone
CREATE INDEX idx_employees_dept_salary ON employees(department_id, salary);

-- Verify index is used
EXPLAIN SELECT * FROM employees WHERE department_id = 2 AND salary > 70000;
```

### When B-Tree Index is NOT Used

```sql
-- Leading wildcard kills index
WHERE name LIKE '%son'         -- Seq Scan
WHERE name LIKE 'Johns%'       -- Index Scan ✓

-- Function on indexed column
WHERE LOWER(email) = 'a@b.com' -- Seq Scan (index on email not used)
-- Fix: create a functional index
CREATE INDEX idx_email_lower ON employees(LOWER(email));

-- Type mismatch
WHERE department_id = '3'      -- may not use index if types differ

-- OR conditions (PostgreSQL handles some ORs with bitmap scans)
WHERE salary < 50000 OR salary > 120000  -- may use bitmap OR

-- NOT and != operators often can't use B-Tree effectively
WHERE department_id != 2       -- often Seq Scan
```

### Hash Index

```sql
-- Optimized for = only (not ranges)
CREATE INDEX idx_email_hash ON employees USING HASH(email);
-- Better than B-Tree for exact equality on high-cardinality columns
```

### Partial Index — Index Only a Subset

```sql
-- Index only active employees (smaller, faster)
CREATE INDEX idx_active_employees ON employees(salary)
WHERE status = 'active';

-- Queries must have the same WHERE clause to use this index
SELECT * FROM employees WHERE status = 'active' AND salary > 80000;
```

### Covering Index (Index Only Scan)

```sql
-- Include all columns needed by query so no heap fetch is needed
CREATE INDEX idx_covering ON employees(department_id)
INCLUDE (first_name, salary);

-- This query now does an Index Only Scan (fastest possible)
SELECT first_name, salary FROM employees WHERE department_id = 3;
```

---

## 4. Common Slow Query Patterns and Fixes

### Pattern 1: Missing Index on JOIN Key

```sql
-- Slow: no index on orders.customer_id
SELECT c.customer_name, COUNT(o.order_id)
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id  -- Seq Scan on orders
GROUP BY c.customer_name;

-- Fix: add index on FK column
CREATE INDEX idx_orders_customer_id ON orders(customer_id);
```

### Pattern 2: SELECT * — Fetching Unnecessary Columns

```sql
-- Slow: fetches all columns, can't use covering index
SELECT * FROM employees WHERE department_id = 3;

-- Fast: only needed columns (enables covering index)
SELECT employee_id, first_name, salary FROM employees WHERE department_id = 3;
```

### Pattern 3: Function on Indexed Column

```sql
-- Slow: disables index on hire_date
WHERE EXTRACT(YEAR FROM hire_date) = 2023

-- Fast: use range comparison instead
WHERE hire_date >= '2023-01-01' AND hire_date < '2024-01-01'
```

### Pattern 4: Correlated Subquery in SELECT (N+1)

```sql
-- Slow: executes the subquery once per employee row
SELECT
    employee_id,
    (SELECT COUNT(*) FROM orders WHERE assigned_employee_id = e.employee_id) AS order_count
FROM employees e;

-- Fast: LEFT JOIN + GROUP BY
SELECT e.employee_id, COUNT(o.order_id) AS order_count
FROM employees e
LEFT JOIN orders o ON o.assigned_employee_id = e.employee_id
GROUP BY e.employee_id;
```

### Pattern 5: DISTINCT Instead of GROUP BY

```sql
-- Slow for large result sets
SELECT DISTINCT customer_id FROM orders WHERE order_date > '2024-01-01';

-- Often faster when you need counts too
SELECT customer_id FROM orders WHERE order_date > '2024-01-01' GROUP BY customer_id;
```

### Pattern 6: OFFSET Pagination on Large Tables

```sql
-- Slow: OFFSET N reads and discards N rows every time
SELECT * FROM orders ORDER BY order_id LIMIT 20 OFFSET 10000;

-- Fast: Keyset (cursor) pagination
SELECT * FROM orders WHERE order_id > :last_seen_id ORDER BY order_id LIMIT 20;
```

---

## 5. Statistics and ANALYZE

```sql
-- Update table statistics (run after bulk loads)
ANALYZE employees;

-- View estimated row counts the planner uses
SELECT relname, reltuples AS estimated_rows, relpages
FROM pg_class
WHERE relname = 'employees';

-- View index usage statistics
SELECT
    indexname,
    idx_scan      AS times_used,
    idx_tup_read  AS tuples_read,
    idx_tup_fetch AS tuples_fetched
FROM pg_stat_user_indexes
WHERE relname = 'employees'
ORDER BY idx_scan DESC;

-- Find unused indexes (candidates for removal)
SELECT indexname, idx_scan
FROM pg_stat_user_indexes
WHERE relname = 'employees'
  AND idx_scan = 0;
```

---

## 6. The Optimization Checklist

When asked "optimize this query" in an interview:

1. **EXPLAIN ANALYZE** — find the bottleneck node
2. **Check for Seq Scans** — are indexes missing?
3. **Check for bad row estimates** — run ANALYZE on the table
4. **Eliminate unnecessary columns** — replace SELECT * with specific columns
5. **Move filtering early** — WHERE before JOIN where possible (planner usually handles this)
6. **Replace correlated subqueries** — use JOINs or window functions
7. **Check join order** — smaller tables should be outer in nested loops
8. **Consider partitioning** — for very large tables, partition by date or region

---

## 7. Index Trade-offs — What Interviewers Want to Hear

| Benefit | Cost |
|---------|------|
| Faster SELECT, WHERE, JOIN | Slower INSERT, UPDATE, DELETE |
| Faster ORDER BY (pre-sorted) | Extra disk space |
| Enables Index Only Scan | Index maintenance overhead |

**Rule of thumb:** Add indexes for columns that appear in:
- `WHERE` clauses with high selectivity (eliminates many rows)
- `JOIN` conditions (foreign keys almost always need indexes)
- `ORDER BY` and `GROUP BY` on large result sets

**Don't index:** Boolean columns (low cardinality), columns rarely queried, very small tables.

---

## Practice Problems

1. **[Medium]** EXPLAIN this slow query and identify why it's slow → [solution](../../problems/medium/011_explain_missing_index.md)
2. **[Hard]** Rewrite this N+1 correlated subquery to use JOINs → [solution](../../problems/hard/007_eliminate_correlated_subquery.md)
3. **[Hard]** Design a composite index strategy for a given query workload → [solution](../../problems/hard/008_composite_index_design.md)

---

## Interview Insights

- **Always mention EXPLAIN ANALYZE first** — shows you don't guess, you measure
- **"It depends"** is often the right answer for indexes — explain cardinality, selectivity, write vs read ratio
- **The planner is smart but not perfect** — bad statistics or stale ANALYZE can cause bad plans; vacuum and analyze regularly
- **Index selectivity:** High cardinality (many unique values) → index helps. Low cardinality (gender M/F) → full scan may be faster
- **Vacuuming** in PostgreSQL reclaims dead tuples; without it, tables bloat and scans slow down
