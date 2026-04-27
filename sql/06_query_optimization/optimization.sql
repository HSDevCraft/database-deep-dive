-- =============================================================================
-- Module 06: Query Optimization — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Schema Setup: large-ish table for optimization demos
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS products CASCADE;

CREATE TABLE customers (
    customer_id   SERIAL PRIMARY KEY,
    email         VARCHAR(200) UNIQUE NOT NULL,
    country       VARCHAR(50),
    status        VARCHAR(20) DEFAULT 'active',
    created_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE products (
    product_id    SERIAL PRIMARY KEY,
    name          VARCHAR(200),
    category      VARCHAR(50),
    price         NUMERIC(10,2),
    is_active     BOOLEAN DEFAULT TRUE
);

CREATE TABLE orders (
    order_id      SERIAL PRIMARY KEY,
    customer_id   INT NOT NULL REFERENCES customers(customer_id),
    status        VARCHAR(20) NOT NULL DEFAULT 'pending',
    order_date    TIMESTAMP NOT NULL DEFAULT NOW(),
    total_amount  NUMERIC(12,2)
);

CREATE TABLE order_items (
    item_id       SERIAL PRIMARY KEY,
    order_id      INT NOT NULL REFERENCES orders(order_id),
    product_id    INT NOT NULL REFERENCES products(product_id),
    quantity      INT NOT NULL,
    unit_price    NUMERIC(10,2) NOT NULL
);

-- Seed with enough rows to see planner decisions
INSERT INTO customers (email, country, status)
SELECT
    'user' || g || '@example.com',
    (ARRAY['US','UK','CA','AU','DE','FR','JP','BR'])[1 + (random()*7)::INT],
    (ARRAY['active','active','active','suspended','inactive'])[1 + (random()*4)::INT]
FROM generate_series(1, 10000) g;

INSERT INTO products (name, category, price, is_active)
SELECT
    'Product ' || g,
    (ARRAY['Electronics','Clothing','Books','Home','Sports'])[1 + (random()*4)::INT],
    ROUND((10 + random()*990)::NUMERIC, 2),
    random() > 0.1
FROM generate_series(1, 500) g;

INSERT INTO orders (customer_id, status, order_date, total_amount)
SELECT
    1 + (random() * 9999)::INT,
    (ARRAY['pending','confirmed','shipped','delivered','cancelled'])[1 + (random()*4)::INT],
    NOW() - (random() * 365 * 2 || ' days')::INTERVAL,
    ROUND((20 + random() * 980)::NUMERIC, 2)
FROM generate_series(1, 50000) g;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT
    1 + (random() * 49999)::INT,
    1 + (random() * 499)::INT,
    1 + (random() * 5)::INT,
    ROUND((10 + random() * 490)::NUMERIC, 2)
FROM generate_series(1, 150000) g;

-- Update statistics so planner has accurate estimates
ANALYZE customers;
ANALYZE products;
ANALYZE orders;
ANALYZE order_items;

-- ============================================================
-- 1. EXPLAIN — Reading Basic Plans
-- ============================================================

-- Seq Scan (no index): expected on small/unindexed tables
EXPLAIN SELECT * FROM customers WHERE status = 'suspended';

-- After adding an index:
CREATE INDEX idx_customers_status ON customers(status);
EXPLAIN SELECT * FROM customers WHERE status = 'suspended';
-- Should change to Index Scan (if selectivity is high enough)

-- ============================================================
-- 2. EXPLAIN ANALYZE — Full Execution with Actual Rows
-- ============================================================

-- Compare estimated vs actual rows
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, email FROM customers
WHERE country = 'US' AND status = 'active';

-- ============================================================
-- 3. Composite Index for Multi-Condition Queries
-- ============================================================

-- Query: filter by country AND status
-- Without index: two separate filter passes
EXPLAIN SELECT customer_id FROM customers WHERE country = 'US' AND status = 'active';

-- Composite index: equality columns first, more selective first
CREATE INDEX idx_customers_country_status ON customers(country, status);

EXPLAIN SELECT customer_id FROM customers WHERE country = 'US' AND status = 'active';
-- Should use composite index

-- ============================================================
-- 4. Covering Index (Index Only Scan)
-- ============================================================

-- Query needs: customer_id, email, country
EXPLAIN SELECT customer_id, email FROM customers WHERE country = 'DE';

-- Covering index: all needed columns included
CREATE INDEX idx_customers_country_covering ON customers(country) INCLUDE (customer_id, email);

EXPLAIN SELECT customer_id, email FROM customers WHERE country = 'DE';
-- Shows: "Index Only Scan" — never touches the heap

-- ============================================================
-- 5. Anti-Pattern: Function on Indexed Column
-- ============================================================

-- BAD: function on column disables index
EXPLAIN SELECT * FROM orders WHERE EXTRACT(YEAR FROM order_date) = 2024;

-- GOOD: range predicate uses index
CREATE INDEX idx_orders_date ON orders(order_date);
EXPLAIN SELECT * FROM orders
WHERE order_date >= '2024-01-01' AND order_date < '2025-01-01';

-- ============================================================
-- 6. Anti-Pattern: SELECT * vs Projected Columns
-- ============================================================

-- Without index: seq scan
EXPLAIN ANALYZE SELECT * FROM orders WHERE status = 'delivered';

-- With index + covering: index only scan
CREATE INDEX idx_orders_status_covering ON orders(status) INCLUDE (order_id, customer_id, order_date, total_amount);
EXPLAIN ANALYZE SELECT order_id, customer_id, order_date, total_amount
FROM orders WHERE status = 'delivered';

-- ============================================================
-- 7. Partial Index — Only Index Active Records
-- ============================================================

-- Index only active products (saves space, faster lookups)
CREATE INDEX idx_products_active_category
ON products(category)
WHERE is_active = TRUE;

-- Query MUST include the partial index condition
EXPLAIN SELECT product_id, name FROM products
WHERE category = 'Electronics' AND is_active = TRUE;

-- ============================================================
-- 8. Join Performance: Hash Join vs Nested Loop
-- ============================================================

-- Force nested loop (bad for large tables)
SET enable_hashjoin = OFF;
EXPLAIN ANALYZE
SELECT o.order_id, c.email, o.total_amount
FROM orders o JOIN customers c ON o.customer_id = c.customer_id
WHERE o.status = 'delivered' LIMIT 100;

-- Re-enable hash join (normally better for large joins)
SET enable_hashjoin = ON;
EXPLAIN ANALYZE
SELECT o.order_id, c.email, o.total_amount
FROM orders o JOIN customers c ON o.customer_id = c.customer_id
WHERE o.status = 'delivered' LIMIT 100;

-- ============================================================
-- 9. Finding Slow Queries with pg_stat_statements
-- ============================================================

CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Top 10 slowest queries by average time
SELECT
    LEFT(query, 80)            AS query_preview,
    calls,
    ROUND(mean_exec_time, 2)   AS avg_ms,
    ROUND(total_exec_time, 2)  AS total_ms
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;

-- Find unused indexes (candidates for removal)
SELECT
    relname       AS table_name,
    indexname,
    idx_scan      AS times_used,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
  AND idx_scan < 10
ORDER BY pg_relation_size(indexrelid) DESC;

-- ============================================================
-- 10. Keyset (Cursor-Based) Pagination vs OFFSET
-- ============================================================

-- OFFSET pagination: reads and discards all prior rows (slow at page 1000+)
EXPLAIN ANALYZE
SELECT order_id, order_date, total_amount FROM orders
ORDER BY order_id LIMIT 20 OFFSET 10000;

-- Keyset pagination: always fast regardless of page number
EXPLAIN ANALYZE
SELECT order_id, order_date, total_amount FROM orders
WHERE order_id > 10000   -- cursor: last seen order_id
ORDER BY order_id LIMIT 20;

-- ============================================================
-- 11. Maintenance: VACUUM and ANALYZE
-- ============================================================

-- Check table bloat / dead tuples
SELECT relname, n_dead_tup, n_live_tup,
       ROUND(100.0 * n_dead_tup / NULLIF(n_dead_tup + n_live_tup, 0), 1) AS dead_pct
FROM pg_stat_user_tables
WHERE schemaname = 'public'
ORDER BY n_dead_tup DESC;

-- Manual vacuum and analyze
VACUUM ANALYZE orders;
VACUUM ANALYZE order_items;
