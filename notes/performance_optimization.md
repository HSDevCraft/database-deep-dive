# Performance Optimization

> Identify bottlenecks, fix slow queries, and design for scale. The "optimize this" interview guide.

---

## 1. The Optimization Mindset

**Rule 1: Measure before optimizing.** Never guess — use EXPLAIN ANALYZE.  
**Rule 2: Fix the worst bottleneck first.** Don't micro-optimize a 10ms query when a 30s one exists.  
**Rule 3: Understand the access pattern.** A query that runs once/day doesn't need the same attention as one running 10,000 times/second.

---

## 2. EXPLAIN ANALYZE — Reading the Output

```sql
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT e.first_name, d.department_name
FROM employees e
JOIN departments d ON e.department_id = d.department_id
WHERE e.salary > 80000;
```

```
Hash Join  (cost=1.07..2.75 rows=5 width=21) (actual time=0.082..0.092 rows=5 loops=1)
  Hash Cond: (e.department_id = d.department_id)
  Buffers: shared hit=2
  ->  Seq Scan on employees  (cost=0.00..1.14 rows=14 width=17) (actual time=0.012..0.018 rows=14 loops=1)
      Buffers: shared hit=1
  ->  Hash  (cost=1.05..1.05 rows=5 width=12) (actual time=0.033..0.033 rows=5 loops=1)
        Buckets: 1024  Batches: 1  Memory Usage: 9kB
        Buffers: shared hit=1
        ->  Seq Scan on departments  (cost=0.00..1.05 rows=5 width=12) (actual time=0.008..0.012 rows=5 loops=1)
               Buffers: shared hit=1
Planning Time: 0.315 ms
Execution Time: 0.148 ms
```

### Key Nodes to Identify

| Node | Good Sign | Bad Sign |
|------|-----------|---------|
| `Seq Scan` | On small tables | On large tables (millions of rows) |
| `Index Scan` | Selective queries | High-row-estimate mismatch |
| `Index Only Scan` | Best possible for read | N/A |
| `Bitmap Heap Scan` | OR conditions | Recheck conditions on many rows |
| `Hash Join` | Equal cardinality joins | Large hash table (spills to disk) |
| `Nested Loop` | Small inner table | Large inner table (explosive) |
| `Merge Join` | Pre-sorted inputs | Sort cost on large tables |
| `Sort` | Required for ORDER BY | Large external sort (disk-based) |

### Detecting Problems in EXPLAIN

```
-- PROBLEM 1: Row estimate mismatch (planner is wrong)
Seq Scan on orders  (cost=0.00..5000.00 rows=3 width=50) (actual time=0.012..2000 rows=500000)
-- Estimated 3 rows, actual 500,000 → run ANALYZE to update statistics

-- PROBLEM 2: Large hash table spills to disk
Hash  (Batches: 4 ...)  -- Batches > 1 = disk spill, needs work_mem tuned

-- PROBLEM 3: Repeated loop (nested loop on large table)
Nested Loop  (... loops=50000)  -- 50,000 iterations on inner table!

-- PROBLEM 4: Filter removes almost all rows after seq scan
Seq Scan on employees  (... rows=1 loops=1)
  Filter: (salary > 200000)
  Rows Removed by Filter: 999999  -- scanned 1M rows to get 1 → needs an index!
```

---

## 3. Common Query Anti-Patterns and Fixes

### Anti-Pattern 1: SELECT *

```sql
-- BAD: fetches all columns, can't use covering index, more network traffic
SELECT * FROM orders WHERE customer_id = 123;

-- GOOD: fetch only needed columns (enables covering index, less I/O)
SELECT order_id, order_date, total_amount FROM orders WHERE customer_id = 123;
```

### Anti-Pattern 2: Function on Indexed Column

```sql
-- BAD: disables index on order_date
WHERE YEAR(order_date) = 2024                  -- MySQL
WHERE EXTRACT(YEAR FROM order_date) = 2024     -- PostgreSQL

-- GOOD: range comparison uses index
WHERE order_date >= '2024-01-01' AND order_date < '2025-01-01'
```

### Anti-Pattern 3: Implicit Type Conversion

```sql
-- BAD: customer_id is INT, but we pass a STRING → type cast disables index
WHERE customer_id = '123'   -- string literal vs integer column

-- GOOD: use the correct type
WHERE customer_id = 123
```

### Anti-Pattern 4: OR on Different Columns

```sql
-- BAD: can't use a single index for OR across different columns
WHERE last_name = 'Smith' OR first_name = 'Alice'

-- GOOD: UNION (each branch can use its own index)
SELECT employee_id FROM employees WHERE last_name = 'Smith'
UNION
SELECT employee_id FROM employees WHERE first_name = 'Alice';
```

### Anti-Pattern 5: LIKE with Leading Wildcard

```sql
-- BAD: can't use B-Tree index
WHERE name LIKE '%son'

-- If you need suffix search: use reverse index or full-text search
CREATE INDEX idx_name_reverse ON employees(REVERSE(first_name));
WHERE REVERSE(first_name) LIKE REVERSE('%son')  -- now uses index!

-- Or use full-text for arbitrary text search
WHERE to_tsvector('english', name) @@ to_tsquery('son:*')
```

### Anti-Pattern 6: Correlated Subquery (N+1)

```sql
-- BAD: runs one subquery PER employee row → O(n) queries
SELECT
    e.employee_id,
    (SELECT COUNT(*) FROM projects p WHERE p.lead_id = e.employee_id) AS project_count
FROM employees e;

-- GOOD: single scan with LEFT JOIN + GROUP BY
SELECT e.employee_id, COUNT(p.project_id) AS project_count
FROM employees e
LEFT JOIN projects p ON p.lead_id = e.employee_id
GROUP BY e.employee_id;
```

### Anti-Pattern 7: DISTINCT Used to Hide Missing JOIN

```sql
-- BAD: DISTINCT is compensating for a Cartesian product caused by a missing join condition
SELECT DISTINCT c.customer_id, c.customer_name
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id;  -- forgot to deduplicate
-- Getting N rows per customer (one per order item) → DISTINCT hides the problem

-- GOOD: fix the join or aggregate properly
SELECT c.customer_id, c.customer_name, COUNT(DISTINCT o.order_id) AS order_count
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.customer_name;
```

### Anti-Pattern 8: OFFSET Pagination on Large Tables

```sql
-- BAD: OFFSET 10000 reads and discards 10,000 rows every time
SELECT * FROM events ORDER BY event_id LIMIT 20 OFFSET 10000;

-- GOOD: Keyset pagination (cursor-based) — only reads the 20 rows you need
SELECT * FROM events
WHERE event_id > :last_seen_event_id    -- cursor from previous page
ORDER BY event_id
LIMIT 20;
```

---

## 4. Query Rewriting Techniques

### Push Filters Down (Predicate Pushdown)

```sql
-- LESS EFFICIENT: filter after join
SELECT c.name, o.total
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
WHERE c.city = 'New York' AND o.total > 1000;

-- MORE EFFICIENT: filter before join (reduces join size)
-- The planner usually does this automatically, but good to write explicitly:
SELECT c.name, o.total
FROM (SELECT * FROM customers WHERE city = 'New York') c
JOIN (SELECT * FROM orders WHERE total > 1000) o ON c.customer_id = o.customer_id;
```

### Replace Subquery with JOIN

```sql
-- SLOWER: subquery executes per row (correlated)
SELECT * FROM products p
WHERE p.price > (SELECT AVG(price) FROM products WHERE category = p.category);

-- FASTER: join to pre-aggregated result
SELECT p.*
FROM products p
JOIN (
    SELECT category, AVG(price) AS avg_price
    FROM products GROUP BY category
) avg ON p.category = avg.category
WHERE p.price > avg.avg_price;
```

### Pre-Aggregate Before JOIN

```sql
-- SLOWER: join all rows, then aggregate
SELECT c.customer_name, SUM(oi.quantity * oi.unit_price) AS revenue
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY c.customer_name;

-- FASTER: aggregate first, then join (fewer rows to join)
SELECT c.customer_name, r.revenue
FROM customers c
JOIN (
    SELECT o.customer_id, SUM(oi.quantity * oi.unit_price) AS revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY o.customer_id
) r ON c.customer_id = r.customer_id;
```

---

## 5. Configuration Parameters

```sql
-- work_mem: memory per sort/hash operation per query
-- Default: 4MB — too low for large analytic queries
SET work_mem = '256MB';  -- per session
-- postgresql.conf: work_mem = 64MB  (global default)

-- Check if hash join spills to disk (set work_mem higher if Batches > 1)
EXPLAIN (ANALYZE, BUFFERS) SELECT ...;

-- shared_buffers: PostgreSQL's data cache
-- postgresql.conf: shared_buffers = '25% of RAM'
-- e.g., on 32GB server: shared_buffers = 8GB

-- effective_cache_size: hint to planner about OS cache available
-- postgresql.conf: effective_cache_size = '75% of RAM'

-- maintenance_work_mem: memory for VACUUM, CREATE INDEX, etc.
-- postgresql.conf: maintenance_work_mem = '512MB'

-- max_parallel_workers_per_gather: parallel query workers
-- postgresql.conf: max_parallel_workers_per_gather = 4
```

---

## 6. Monitoring Slow Queries

```sql
-- Enable slow query logging (postgresql.conf)
-- log_min_duration_statement = 1000  -- log queries > 1 second

-- pg_stat_statements extension: tracks query statistics
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Find the slowest queries by total time
SELECT
    LEFT(query, 60) AS query_snippet,
    calls,
    ROUND(total_exec_time::NUMERIC, 2) AS total_ms,
    ROUND(mean_exec_time::NUMERIC, 2)  AS avg_ms,
    ROUND(max_exec_time::NUMERIC, 2)   AS max_ms,
    rows
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 20;

-- Find queries with worst row estimate mismatch (planner is bad)
SELECT
    LEFT(query, 60) AS query_snippet,
    rows AS actual_rows,
    100 * shared_blks_read / NULLIF(shared_blks_hit + shared_blks_read, 0) AS cache_miss_pct
FROM pg_stat_statements
WHERE calls > 100
ORDER BY cache_miss_pct DESC;
```

---

## 7. Materialized Views — Cache Complex Queries

```sql
-- Create a materialized view for expensive aggregation
CREATE MATERIALIZED VIEW mv_daily_revenue AS
SELECT
    DATE_TRUNC('day', order_date) AS day,
    COUNT(*) AS order_count,
    SUM(total_amount) AS revenue
FROM orders
WHERE order_date >= CURRENT_DATE - INTERVAL '1 year'
GROUP BY 1;

-- Create index on the materialized view for fast lookups
CREATE INDEX idx_mv_daily_revenue_day ON mv_daily_revenue(day);

-- Query the fast cached version
SELECT * FROM mv_daily_revenue WHERE day >= CURRENT_DATE - INTERVAL '30 days';

-- Refresh (re-run the underlying query)
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_daily_revenue;  -- doesn't lock reads
-- Schedule this with pg_cron or an external job scheduler
```

---

## 8. Performance Optimization Checklist

When given a slow query to optimize:

```
Step 1: EXPLAIN ANALYZE — find the bottleneck node
Step 2: Check Seq Scan on large table → add index
Step 3: Check row estimate mismatch → ANALYZE the table
Step 4: Check SELECT * → replace with specific columns
Step 5: Check function on indexed column → rewrite predicate
Step 6: Check OFFSET pagination → switch to keyset pagination
Step 7: Check correlated subquery → rewrite as JOIN
Step 8: Check hash join batches > 1 → increase work_mem
Step 9: Check parallel plan → increase max_parallel_workers
Step 10: Consider materialized view if query is complex and runs often
```

---

## Interview Insights

- **Start with EXPLAIN ANALYZE** — never say "add an index" without seeing the query plan first
- **"What would you do with this slow query?"** — systematic checklist: measure → identify bottleneck → fix → measure again
- **work_mem** is the most commonly tuned parameter for analytics queries — mention it to show depth
- **pg_stat_statements** is the first place to look for slow queries in production — shows you know production tooling
- **Materialized views** are the right answer for expensive dashboards and reports that don't need real-time data
- **Cache hit rate target** for production: `shared_blks_hit / (shared_blks_hit + shared_blks_read) > 99%`
