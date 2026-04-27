-- =============================================================================
-- Module 07: Advanced SQL Patterns — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Schema Setup
DROP TABLE IF EXISTS user_logins CASCADE;
DROP TABLE IF EXISTS sales CASCADE;
DROP TABLE IF EXISTS inventory CASCADE;

CREATE TABLE user_logins (
    user_id    INT,
    login_date DATE,
    PRIMARY KEY (user_id, login_date)
);

CREATE TABLE sales (
    sale_id    SERIAL PRIMARY KEY,
    rep_id     INT,
    category   VARCHAR(50),
    sale_date  DATE NOT NULL,
    amount     NUMERIC(10,2)
);

CREATE TABLE inventory (
    item_id    SERIAL PRIMARY KEY,
    sku        VARCHAR(20) UNIQUE NOT NULL,
    name       VARCHAR(100),
    qty        INT DEFAULT 0
);

-- Seed Data
INSERT INTO user_logins VALUES
    (1,'2024-01-01'),(1,'2024-01-02'),(1,'2024-01-03'),          -- streak of 3
    (1,'2024-01-05'),(1,'2024-01-06'),                            -- streak of 2
    (1,'2024-01-10'),                                             -- streak of 1
    (2,'2024-01-01'),(2,'2024-01-02'),(2,'2024-01-03'),
    (2,'2024-01-04'),(2,'2024-01-05'),                            -- streak of 5
    (3,'2024-01-15');

INSERT INTO sales (rep_id, category, sale_date, amount) VALUES
    (1,'Electronics','2024-01-05', 450.00),
    (1,'Clothing',   '2024-01-08', 120.00),
    (1,'Electronics','2024-01-12', 890.00),
    (2,'Electronics','2024-01-06', 340.00),
    (2,'Books',      '2024-01-09',  55.00),
    (2,'Electronics','2024-01-15', 720.00),
    (3,'Clothing',   '2024-01-07', 200.00),
    (3,'Clothing',   '2024-01-14', 180.00),
    (3,'Books',      '2024-01-20',  40.00),
    (1,'Electronics','2024-02-03', 560.00),
    (2,'Books',      '2024-02-10',  85.00),
    (3,'Clothing',   '2024-02-15', 220.00);

-- ============================================================
-- 1. GAPS & ISLANDS — Consecutive Login Streaks
-- ============================================================

-- Key insight: for consecutive dates, date - ROW_NUMBER() is constant per island
WITH numbered AS (
    SELECT
        user_id,
        login_date,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date) AS rn
    FROM user_logins
),
grouped AS (
    SELECT
        user_id,
        login_date,
        login_date - (rn || ' days')::INTERVAL AS grp_date  -- constant within an island
    FROM numbered
)
SELECT
    user_id,
    grp_date,
    MIN(login_date) AS streak_start,
    MAX(login_date) AS streak_end,
    COUNT(*)        AS streak_length
FROM grouped
GROUP BY user_id, grp_date
ORDER BY user_id, streak_start;

-- ============================================================
-- 2. GAPS — Detect Missing Dates in a Sequence
-- ============================================================

WITH date_series AS (
    SELECT generate_series('2024-01-01'::DATE, '2024-01-10'::DATE, '1 day')::DATE AS expected_date
),
user_1_logins AS (
    SELECT login_date FROM user_logins WHERE user_id = 1
)
SELECT ds.expected_date AS missing_date
FROM date_series ds
LEFT JOIN user_1_logins l ON ds.expected_date = l.login_date
WHERE l.login_date IS NULL
ORDER BY ds.expected_date;

-- ============================================================
-- 3. GAPS — Missing IDs in a Sequence
-- ============================================================

-- Find gaps in item_id sequence
WITH id_gaps AS (
    SELECT
        item_id,
        LEAD(item_id) OVER (ORDER BY item_id) AS next_id
    FROM inventory
)
SELECT
    item_id + 1    AS gap_start,
    next_id - 1    AS gap_end,
    next_id - item_id - 1 AS gap_size
FROM id_gaps
WHERE next_id > item_id + 1;

-- ============================================================
-- 4. PIVOT — Rows to Columns (Monthly Sales by Category)
-- ============================================================

SELECT
    TO_CHAR(sale_date, 'YYYY-MM')             AS month,
    SUM(amount) FILTER (WHERE category = 'Electronics') AS electronics,
    SUM(amount) FILTER (WHERE category = 'Clothing')    AS clothing,
    SUM(amount) FILTER (WHERE category = 'Books')       AS books,
    SUM(amount)                                         AS total
FROM sales
GROUP BY TO_CHAR(sale_date, 'YYYY-MM')
ORDER BY month;

-- CASE WHEN version (more portable)
SELECT
    TO_CHAR(sale_date, 'YYYY-MM')                              AS month,
    SUM(CASE WHEN category = 'Electronics' THEN amount END)    AS electronics,
    SUM(CASE WHEN category = 'Clothing'    THEN amount END)    AS clothing,
    SUM(CASE WHEN category = 'Books'       THEN amount END)    AS books
FROM sales
GROUP BY TO_CHAR(sale_date, 'YYYY-MM')
ORDER BY month;

-- ============================================================
-- 5. UNPIVOT — Columns to Rows
-- ============================================================

-- Convert quarterly columns back to rows using UNION ALL
WITH quarterly_data (product, q1, q2, q3, q4) AS (
    VALUES
        ('Widget Pro',  12000, 14000, 15500, 18000),
        ('Widget Lite',  8000,  9500, 10200, 12000),
        ('DataPack',     3000,  3500,  4100,  4800)
)
SELECT product, 'Q1' AS quarter, q1 AS revenue FROM quarterly_data
UNION ALL
SELECT product, 'Q2', q2 FROM quarterly_data
UNION ALL
SELECT product, 'Q3', q3 FROM quarterly_data
UNION ALL
SELECT product, 'Q4', q4 FROM quarterly_data
ORDER BY product, quarter;

-- ============================================================
-- 6. TOP-N PER GROUP — Top 2 Sales Reps Per Category
-- ============================================================

SELECT category, rep_id, total_sales, category_rank
FROM (
    SELECT
        category,
        rep_id,
        SUM(amount)                                        AS total_sales,
        DENSE_RANK() OVER (
            PARTITION BY category ORDER BY SUM(amount) DESC
        )                                                  AS category_rank
    FROM sales
    GROUP BY category, rep_id
) ranked
WHERE category_rank <= 2
ORDER BY category, category_rank;

-- ============================================================
-- 7. SESSIONIZATION — Group Events into Sessions (30-min gap)
-- ============================================================

-- Simulate click events
WITH click_events (user_id, event_time) AS (
    VALUES
        (1, TIMESTAMP '2024-03-01 10:00:00'),
        (1, TIMESTAMP '2024-03-01 10:05:00'),
        (1, TIMESTAMP '2024-03-01 10:12:00'),
        (1, TIMESTAMP '2024-03-01 11:00:00'),  -- 48 min gap → new session
        (1, TIMESTAMP '2024-03-01 11:10:00'),
        (2, TIMESTAMP '2024-03-01 09:00:00'),
        (2, TIMESTAMP '2024-03-01 09:45:00')   -- 45 min gap → new session
),
flagged AS (
    SELECT
        user_id,
        event_time,
        CASE
            WHEN event_time - LAG(event_time) OVER (PARTITION BY user_id ORDER BY event_time)
                 > INTERVAL '30 minutes'
              OR LAG(event_time) OVER (PARTITION BY user_id ORDER BY event_time) IS NULL
            THEN 1 ELSE 0
        END AS new_session_flag
    FROM click_events
),
sessions AS (
    SELECT
        user_id,
        event_time,
        SUM(new_session_flag) OVER (
            PARTITION BY user_id ORDER BY event_time
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS session_id
    FROM flagged
)
SELECT
    user_id,
    session_id,
    MIN(event_time)                          AS session_start,
    MAX(event_time)                          AS session_end,
    COUNT(*)                                 AS event_count,
    EXTRACT(EPOCH FROM MAX(event_time) - MIN(event_time)) / 60 AS duration_minutes
FROM sessions
GROUP BY user_id, session_id
ORDER BY user_id, session_id;

-- ============================================================
-- 8. DATE SPINE — Fill Missing Dates with 0
-- ============================================================

WITH date_spine AS (
    SELECT generate_series('2024-01-01'::DATE, '2024-02-28'::DATE, '1 day')::DATE AS dt
),
daily_sales AS (
    SELECT sale_date, SUM(amount) AS revenue
    FROM sales GROUP BY sale_date
)
SELECT
    ds.dt            AS sale_date,
    COALESCE(s.revenue, 0) AS revenue
FROM date_spine ds
LEFT JOIN daily_sales s ON ds.dt = s.sale_date
ORDER BY ds.dt;

-- ============================================================
-- 9. DUPLICATE DETECTION AND REMOVAL
-- ============================================================

-- Find duplicates (same sku, different item_id)
INSERT INTO inventory (sku, name, qty) VALUES
    ('SKU-001','Widget A', 10),
    ('SKU-002','Widget B', 5),
    ('SKU-001','Widget A', 10),  -- duplicate!
    ('SKU-003','Widget C', 8);

-- Detect
SELECT sku, COUNT(*) AS duplicates
FROM inventory
GROUP BY sku
HAVING COUNT(*) > 1;

-- Remove duplicates (keep lowest item_id)
DELETE FROM inventory
WHERE item_id NOT IN (
    SELECT MIN(item_id) FROM inventory GROUP BY sku
);

-- ============================================================
-- 10. CUMULATIVE DISTRIBUTION — Revenue Percentiles
-- ============================================================

SELECT
    rep_id,
    SUM(amount)                                                     AS total_revenue,
    ROUND(CUME_DIST()    OVER (ORDER BY SUM(amount))::NUMERIC, 3)  AS cume_dist,
    ROUND(PERCENT_RANK() OVER (ORDER BY SUM(amount))::NUMERIC, 3)  AS pct_rank,
    NTILE(4) OVER (ORDER BY SUM(amount))                           AS quartile
FROM sales
GROUP BY rep_id
ORDER BY total_revenue;
