-- =============================================================================
-- Module 03: Aggregations — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Schema Setup
DROP TABLE IF EXISTS sales CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS regions CASCADE;

CREATE TABLE regions (
    region_id   SERIAL PRIMARY KEY,
    region_name VARCHAR(50) NOT NULL
);

CREATE TABLE products (
    product_id   SERIAL PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category     VARCHAR(50) NOT NULL,
    unit_cost    NUMERIC(8,2)
);

CREATE TABLE sales (
    sale_id     SERIAL PRIMARY KEY,
    product_id  INT REFERENCES products(product_id),
    region_id   INT REFERENCES regions(region_id),
    sale_date   DATE NOT NULL,
    quantity    INT NOT NULL CHECK (quantity > 0),
    unit_price  NUMERIC(8,2) NOT NULL,
    rep_name    VARCHAR(100),
    commission  NUMERIC(8,2)  -- nullable: not all reps get commission
);

-- Seed Data
INSERT INTO regions (region_name) VALUES ('North'),('South'),('East'),('West'),('Central');

INSERT INTO products (product_name, category, unit_cost) VALUES
    ('Widget Pro',   'Hardware',  45.00),
    ('Widget Lite',  'Hardware',  20.00),
    ('DataPack',     'Software',   8.00),
    ('SupportPlus',  'Service',   15.00),
    ('Widget Ultra', 'Hardware',  85.00);

INSERT INTO sales (product_id, region_id, sale_date, quantity, unit_price, rep_name, commission) VALUES
    (1, 1, '2024-01-05',  3, 100.00, 'Alice',  150.00),
    (2, 1, '2024-01-10',  5,  45.00, 'Alice',   90.00),
    (3, 2, '2024-01-12',  8,  20.00, 'Bob',     64.00),
    (1, 3, '2024-01-15',  2, 100.00, 'Carol',  100.00),
    (4, 4, '2024-01-18', 10,  30.00, 'Dave',     NULL),
    (5, 1, '2024-02-02',  1, 200.00, 'Alice',  100.00),
    (1, 2, '2024-02-08',  4, 100.00, 'Bob',    200.00),
    (2, 5, '2024-02-12',  6,  45.00, 'Eve',     108.00),
    (3, 1, '2024-02-20',  12, 20.00, 'Alice',   96.00),
    (5, 3, '2024-03-01',  2, 200.00, 'Carol',  200.00),
    (1, 4, '2024-03-05',  5, 100.00, 'Dave',     NULL),
    (4, 5, '2024-03-10',  7,  30.00, 'Eve',    105.00),
    (2, 2, '2024-03-15',  3,  45.00, 'Bob',     54.00),
    (5, 1, '2024-03-20',  1, 200.00, 'Alice',  100.00),
    (3, 3, '2024-03-25',  15, 20.00, 'Carol',  120.00);

-- ============================================================
-- 1. Core Aggregates
-- ============================================================

-- Total revenue
SELECT SUM(quantity * unit_price) AS total_revenue FROM sales;

-- Count rows vs count non-null values
SELECT
    COUNT(*)         AS total_rows,
    COUNT(commission) AS reps_with_commission,   -- ignores NULLs
    COUNT(*) - COUNT(commission) AS reps_without
FROM sales;

-- Distinct product count actually sold
SELECT COUNT(DISTINCT product_id) AS products_sold FROM sales;

-- Min/Max sale date
SELECT MIN(sale_date) AS first_sale, MAX(sale_date) AS last_sale FROM sales;

-- ============================================================
-- 2. GROUP BY — Revenue by Category
-- ============================================================
SELECT
    p.category,
    COUNT(*)                                      AS transactions,
    SUM(s.quantity)                               AS units_sold,
    ROUND(SUM(s.quantity * s.unit_price), 2)      AS revenue,
    ROUND(AVG(s.unit_price), 2)                   AS avg_price
FROM sales s
JOIN products p ON s.product_id = p.product_id
GROUP BY p.category
ORDER BY revenue DESC;

-- ============================================================
-- 3. HAVING — Filter Groups After Aggregation
-- ============================================================

-- Reps with > $300 total commission (only non-NULL commissions)
SELECT
    rep_name,
    ROUND(SUM(commission), 2)  AS total_commission,
    COUNT(*)                   AS sales_count
FROM sales
WHERE commission IS NOT NULL
GROUP BY rep_name
HAVING SUM(commission) > 300
ORDER BY total_commission DESC;

-- Regions with average sale > $150
SELECT
    r.region_name,
    ROUND(AVG(s.quantity * s.unit_price), 2) AS avg_sale_value
FROM sales s
JOIN regions r ON s.region_id = r.region_id
GROUP BY r.region_id, r.region_name
HAVING AVG(s.quantity * s.unit_price) > 150;

-- ============================================================
-- 4. Conditional Aggregation
-- ============================================================

-- Revenue split by category using CASE
SELECT
    r.region_name,
    ROUND(SUM(CASE WHEN p.category = 'Hardware' THEN s.quantity * s.unit_price ELSE 0 END), 2) AS hardware_rev,
    ROUND(SUM(CASE WHEN p.category = 'Software' THEN s.quantity * s.unit_price ELSE 0 END), 2) AS software_rev,
    ROUND(SUM(CASE WHEN p.category = 'Service'  THEN s.quantity * s.unit_price ELSE 0 END), 2) AS service_rev,
    ROUND(SUM(s.quantity * s.unit_price), 2)                                                    AS total_rev
FROM sales s
JOIN products p ON s.product_id = p.product_id
JOIN regions r  ON s.region_id  = r.region_id
GROUP BY r.region_id, r.region_name
ORDER BY total_rev DESC;

-- PostgreSQL FILTER shorthand
SELECT
    rep_name,
    COUNT(*) FILTER (WHERE commission IS NOT NULL) AS paid_commissions,
    ROUND(AVG(commission) FILTER (WHERE commission > 100), 2) AS avg_high_commission
FROM sales
GROUP BY rep_name
ORDER BY rep_name;

-- ============================================================
-- 5. ROLLUP — Subtotals and Grand Total
-- ============================================================
SELECT
    COALESCE(p.category, 'TOTAL')   AS category,
    COALESCE(r.region_name, 'ALL')  AS region,
    ROUND(SUM(s.quantity * s.unit_price), 2) AS revenue
FROM sales s
JOIN products p ON s.product_id = p.product_id
JOIN regions r  ON s.region_id  = r.region_id
GROUP BY ROLLUP(p.category, r.region_name)
ORDER BY p.category NULLS LAST, r.region_name NULLS LAST;

-- ============================================================
-- 6. Month-over-Month Comparison
-- ============================================================
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', sale_date)::DATE AS month,
        SUM(quantity * unit_price)           AS revenue
    FROM sales GROUP BY 1
)
SELECT
    TO_CHAR(month, 'YYYY-MM')                                 AS month,
    ROUND(revenue, 2)                                          AS revenue,
    ROUND(LAG(revenue) OVER (ORDER BY month), 2)               AS prev_month,
    ROUND(revenue - LAG(revenue) OVER (ORDER BY month), 2)     AS delta,
    ROUND(
        100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
              / NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1
    )                                                          AS pct_change
FROM monthly ORDER BY month;

-- ============================================================
-- 7. Aggregates vs Subqueries — Products Above Category Average
-- ============================================================
SELECT
    s.sale_id,
    p.product_name,
    p.category,
    s.unit_price,
    cat_avg.avg_price
FROM sales s
JOIN products p ON s.product_id = p.product_id
JOIN (
    SELECT p2.category, ROUND(AVG(s2.unit_price), 2) AS avg_price
    FROM sales s2 JOIN products p2 ON s2.product_id = p2.product_id
    GROUP BY p2.category
) cat_avg ON p.category = cat_avg.category
WHERE s.unit_price > cat_avg.avg_price;
