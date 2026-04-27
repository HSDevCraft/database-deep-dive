-- =============================================================================
-- Module 04: Window Functions — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Setup
CREATE TABLE IF NOT EXISTS daily_sales (
    sale_date      DATE PRIMARY KEY,
    daily_revenue  NUMERIC(12,2)
);

INSERT INTO daily_sales (sale_date, daily_revenue) VALUES
    ('2024-01-01', 1200), ('2024-01-02', 1350), ('2024-01-03', 980),
    ('2024-01-04', 2100), ('2024-01-05', 1750), ('2024-01-06', 890),
    ('2024-01-07', 1600), ('2024-01-08', 2200), ('2024-01-09', 1900),
    ('2024-01-10', 2400), ('2024-01-11', 1100), ('2024-01-12', 1800);

-- =============================================================================
-- 1. Ranking Functions
-- =============================================================================

SELECT
    department_id,
    first_name,
    salary,
    ROW_NUMBER()  OVER (PARTITION BY department_id ORDER BY salary DESC) AS row_num,
    RANK()        OVER (PARTITION BY department_id ORDER BY salary DESC) AS rnk,
    DENSE_RANK()  OVER (PARTITION BY department_id ORDER BY salary DESC) AS dense_rnk,
    NTILE(4)      OVER (PARTITION BY department_id ORDER BY salary ASC)  AS quartile
FROM employees
ORDER BY department_id, salary DESC;

-- =============================================================================
-- 2. Top-3 earners per department (most-asked pattern)
-- =============================================================================

SELECT department_id, first_name, salary, rn
FROM (
    SELECT
        department_id,
        first_name,
        salary,
        ROW_NUMBER() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rn
    FROM employees
) ranked
WHERE rn <= 3
ORDER BY department_id, salary DESC;

-- =============================================================================
-- 3. Second highest salary
-- =============================================================================

-- Method 1: DENSE_RANK in subquery
SELECT salary AS second_highest_salary
FROM (
    SELECT DISTINCT salary,
           DENSE_RANK() OVER (ORDER BY salary DESC) AS rnk
    FROM employees
) r
WHERE rnk = 2;

-- Method 2: MAX with correlated subquery (simpler but slower)
SELECT MAX(salary) AS second_highest_salary
FROM employees
WHERE salary < (SELECT MAX(salary) FROM employees);

-- =============================================================================
-- 4. LAG and LEAD
-- =============================================================================

-- Month-over-month revenue comparison
SELECT
    TO_CHAR(order_date, 'YYYY-MM')                         AS month,
    SUM(total_amount)                                       AS revenue,
    LAG(SUM(total_amount)) OVER (
        ORDER BY TO_CHAR(order_date, 'YYYY-MM')
    )                                                       AS prev_revenue,
    ROUND(
        100.0 * (SUM(total_amount) - LAG(SUM(total_amount)) OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM')))
        / NULLIF(LAG(SUM(total_amount)) OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM')), 0),
        1
    )                                                       AS pct_change
FROM orders
GROUP BY TO_CHAR(order_date, 'YYYY-MM')
ORDER BY month;

-- =============================================================================
-- 5. Running total and cumulative percentage
-- =============================================================================

SELECT
    sale_date,
    daily_revenue,
    SUM(daily_revenue) OVER (ORDER BY sale_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total,
    ROUND(
        100.0 * SUM(daily_revenue) OVER (ORDER BY sale_date ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
              / SUM(daily_revenue) OVER (),
        1
    ) AS cumulative_pct
FROM daily_sales
ORDER BY sale_date;

-- =============================================================================
-- 6. 7-day moving average
-- =============================================================================

SELECT
    sale_date,
    daily_revenue,
    ROUND(AVG(daily_revenue) OVER (
        ORDER BY sale_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 2) AS moving_avg_7d,
    COUNT(*) OVER (
        ORDER BY sale_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS window_size   -- shows actual window size at edges
FROM daily_sales
ORDER BY sale_date;

-- =============================================================================
-- 7. Salary vs department average (comparison pattern)
-- =============================================================================

SELECT
    e.first_name,
    d.department_name,
    e.salary,
    ROUND(AVG(e.salary) OVER (PARTITION BY e.department_id), 2)     AS dept_avg,
    e.salary - AVG(e.salary) OVER (PARTITION BY e.department_id)    AS diff_from_avg,
    MAX(e.salary) OVER (PARTITION BY e.department_id)               AS dept_max,
    ROUND(
        100.0 * e.salary / SUM(e.salary) OVER (PARTITION BY e.department_id),
        1
    )                                                                AS pct_of_payroll
FROM employees e
JOIN departments d ON e.department_id = d.department_id
ORDER BY d.department_name, e.salary DESC;

-- =============================================================================
-- 8. FIRST_VALUE and LAST_VALUE
-- =============================================================================

SELECT
    first_name,
    department_id,
    salary,
    FIRST_VALUE(first_name) OVER (
        PARTITION BY department_id ORDER BY salary DESC
    ) AS highest_earner_in_dept,
    LAST_VALUE(first_name) OVER (
        PARTITION BY department_id ORDER BY salary DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING  -- critical!
    ) AS lowest_earner_in_dept
FROM employees
ORDER BY department_id, salary DESC;

-- =============================================================================
-- 9. Percentile / PERCENT_RANK
-- =============================================================================

SELECT
    first_name,
    salary,
    ROUND(PERCENT_RANK() OVER (ORDER BY salary) * 100, 1) AS salary_percentile,
    ROUND(CUME_DIST()    OVER (ORDER BY salary) * 100, 1) AS cume_dist_pct
FROM employees
ORDER BY salary DESC;

-- Employees above 75th percentile per department
SELECT first_name, department_id, salary, pct_rank
FROM (
    SELECT
        first_name,
        department_id,
        salary,
        PERCENT_RANK() OVER (PARTITION BY department_id ORDER BY salary) AS pct_rank
    FROM employees
) r
WHERE pct_rank >= 0.75
ORDER BY department_id, salary DESC;

-- =============================================================================
-- 10. Median salary per department
-- =============================================================================

SELECT
    department_id,
    COUNT(*)                                                    AS headcount,
    ROUND(AVG(salary), 2)                                       AS mean_salary,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY salary)         AS median_salary,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY salary)        AS p25,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY salary)        AS p75
FROM employees
GROUP BY department_id
ORDER BY department_id;

-- Cleanup
-- DROP TABLE IF EXISTS daily_sales;
