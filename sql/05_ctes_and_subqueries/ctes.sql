-- =============================================================================
-- Module 05: CTEs and Subqueries — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Schema Setup (reuse employees/orders structure)
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS employees CASCADE;
DROP TABLE IF EXISTS departments CASCADE;

CREATE TABLE departments (
    department_id   SERIAL PRIMARY KEY,
    department_name VARCHAR(100) NOT NULL,
    budget          NUMERIC(12,2)
);

CREATE TABLE employees (
    employee_id   SERIAL PRIMARY KEY,
    first_name    VARCHAR(50),
    last_name     VARCHAR(50),
    department_id INT REFERENCES departments(department_id),
    manager_id    INT REFERENCES employees(employee_id),
    salary        NUMERIC(10,2),
    hire_date     DATE
);

CREATE TABLE orders (
    order_id    SERIAL PRIMARY KEY,
    customer_id INT NOT NULL,
    order_date  DATE NOT NULL,
    total       NUMERIC(10,2)
);

CREATE TABLE order_items (
    item_id    SERIAL PRIMARY KEY,
    order_id   INT REFERENCES orders(order_id),
    product_id INT,
    qty        INT,
    price      NUMERIC(8,2)
);

-- Seed
INSERT INTO departments VALUES
    (1,'Engineering',  2000000),
    (2,'Sales',        1500000),
    (3,'Marketing',     800000),
    (4,'Finance',      1000000),
    (5,'HR',            500000);

INSERT INTO employees (first_name, last_name, department_id, manager_id, salary, hire_date) VALUES
    ('Alice',  'Johnson', 1, NULL,   145000, '2018-03-01'),
    ('Bob',    'Smith',   1, 1,       98000, '2019-06-15'),
    ('Carol',  'Davis',   1, 1,       87000, '2020-01-10'),
    ('Dave',   'Wilson',  2, NULL,   125000, '2017-09-01'),
    ('Eve',    'Martinez',2, 4,       72000, '2021-03-20'),
    ('Frank',  'Lee',     2, 4,       68000, '2022-01-15'),
    ('Grace',  'Taylor',  3, NULL,   110000, '2018-07-01'),
    ('Henry',  'Brown',   4, NULL,   130000, '2016-11-01'),
    ('Iris',   'Chen',    4, 8,       92000, '2020-05-01'),
    ('Jack',   'Kim',     5, NULL,    95000, '2019-08-01');

INSERT INTO orders (customer_id, order_date, total) VALUES
    (1, '2024-01-05', 450.00), (1, '2024-01-20', 180.00), (1, '2024-02-10', 320.00),
    (2, '2024-01-10', 890.00), (2, '2024-02-05', 150.00),
    (3, '2024-01-15', 220.00),
    (4, '2024-02-01', 640.00), (4, '2024-02-20', 950.00),
    (5, '2024-03-05', 380.00);

INSERT INTO order_items (order_id, product_id, qty, price) VALUES
    (1,10,2,100.00),(1,11,1,250.00),
    (2,12,3,60.00),
    (3,10,1,100.00),(3,13,2,110.00),
    (4,11,2,250.00),(4,14,3,130.00),
    (5,12,1,60.00),(5,15,2,45.00),
    (6,10,2,100.00),(6,12,1,20.00),
    (7,11,1,250.00),(7,14,2,130.00),(7,13,1,110.00),
    (8,11,2,250.00),(8,14,3,130.00),(8,15,4,45.00),
    (9,10,1,100.00),(9,12,3,60.00),(9,16,1,40.00);

-- ============================================================
-- 1. Scalar Subquery — employees above company average salary
-- ============================================================
SELECT
    first_name,
    salary,
    (SELECT ROUND(AVG(salary),2) FROM employees) AS company_avg,
    salary - (SELECT AVG(salary) FROM employees) AS diff_from_avg
FROM employees
WHERE salary > (SELECT AVG(salary) FROM employees)
ORDER BY salary DESC;

-- ============================================================
-- 2. Correlated Subquery — employees above their dept average
-- ============================================================
SELECT
    e.first_name,
    d.department_name,
    e.salary,
    (SELECT ROUND(AVG(e2.salary),2) FROM employees e2
     WHERE e2.department_id = e.department_id) AS dept_avg
FROM employees e
JOIN departments d ON e.department_id = d.department_id
WHERE e.salary > (
    SELECT AVG(e2.salary) FROM employees e2
    WHERE e2.department_id = e.department_id
)
ORDER BY d.department_name, e.salary DESC;

-- ============================================================
-- 3. IN vs EXISTS — customers with at least 2 orders
-- ============================================================

-- Using IN (builds a value list)
SELECT customer_id FROM orders
WHERE customer_id IN (
    SELECT customer_id FROM orders GROUP BY customer_id HAVING COUNT(*) >= 2
);

-- Using EXISTS (stops at first match — more efficient)
SELECT DISTINCT o1.customer_id
FROM orders o1
WHERE EXISTS (
    SELECT 1 FROM orders o2
    WHERE o2.customer_id = o1.customer_id
      AND o2.order_id    <> o1.order_id
);

-- NOT IN danger demo — use NOT EXISTS instead
-- If any subquery value is NULL, NOT IN returns 0 rows!
-- Safe: NOT EXISTS
SELECT customer_id FROM (SELECT generate_series(1,10) AS customer_id) all_customers
WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = all_customers.customer_id);

-- ============================================================
-- 4. Basic CTE — department revenue share
-- ============================================================
WITH dept_salary AS (
    SELECT
        d.department_name,
        COUNT(e.employee_id)           AS headcount,
        SUM(e.salary)                  AS total_salary
    FROM employees e
    JOIN departments d ON e.department_id = d.department_id
    GROUP BY d.department_id, d.department_name
),
company_total AS (
    SELECT SUM(salary) AS total FROM employees
)
SELECT
    ds.department_name,
    ds.headcount,
    ds.total_salary,
    ROUND(100.0 * ds.total_salary / ct.total, 1) AS pct_of_payroll
FROM dept_salary ds
CROSS JOIN company_total ct
ORDER BY ds.total_salary DESC;

-- ============================================================
-- 5. Multi-step CTE — customer order value tiers
-- ============================================================
WITH customer_totals AS (
    SELECT customer_id, SUM(total) AS lifetime_value
    FROM orders GROUP BY customer_id
),
customer_tiers AS (
    SELECT
        customer_id,
        lifetime_value,
        CASE
            WHEN lifetime_value >= 1000 THEN 'Platinum'
            WHEN lifetime_value >= 500  THEN 'Gold'
            WHEN lifetime_value >= 200  THEN 'Silver'
            ELSE                             'Bronze'
        END AS tier
    FROM customer_totals
)
SELECT tier, COUNT(*) AS customers, ROUND(AVG(lifetime_value), 2) AS avg_ltv
FROM customer_tiers
GROUP BY tier
ORDER BY avg_ltv DESC;

-- ============================================================
-- 6. Recursive CTE — Org Hierarchy
-- ============================================================
WITH RECURSIVE org AS (
    -- Anchor: top-level managers (no manager_id)
    SELECT
        employee_id,
        first_name,
        manager_id,
        0                   AS depth,
        first_name          AS path
    FROM employees
    WHERE manager_id IS NULL

    UNION ALL

    -- Recursive: direct reports
    SELECT
        e.employee_id,
        e.first_name,
        e.manager_id,
        o.depth + 1,
        o.path || ' → ' || e.first_name
    FROM employees e
    JOIN org o ON e.manager_id = o.employee_id
)
SELECT depth, REPEAT('  ', depth) || first_name AS org_tree, path
FROM org
ORDER BY path;

-- ============================================================
-- 7. Recursive CTE — generate a date series (without generate_series)
-- ============================================================
WITH RECURSIVE dates AS (
    SELECT DATE '2024-01-01' AS dt
    UNION ALL
    SELECT dt + 1 FROM dates WHERE dt < DATE '2024-01-31'
)
SELECT dt, TO_CHAR(dt, 'Day') AS day_name
FROM dates
WHERE EXTRACT(DOW FROM dt) NOT IN (0, 6);  -- weekdays only

-- ============================================================
-- 8. CTE vs Subquery Performance Trade-off
-- ============================================================

-- As a subquery (potentially inlined by planner in PG12+)
SELECT e.first_name, e.salary, sub.dept_avg
FROM employees e
JOIN (
    SELECT department_id, ROUND(AVG(salary),2) AS dept_avg
    FROM employees GROUP BY department_id
) sub ON e.department_id = sub.department_id;

-- As a CTE (same result, cleaner to read)
WITH dept_averages AS (
    SELECT department_id, ROUND(AVG(salary),2) AS dept_avg
    FROM employees GROUP BY department_id
)
SELECT e.first_name, e.salary, da.dept_avg
FROM employees e
JOIN dept_averages da ON e.department_id = da.department_id;

-- Force CTE to be materialized (optimization fence) in PostgreSQL 12+
WITH dept_averages AS MATERIALIZED (
    SELECT department_id, ROUND(AVG(salary),2) AS dept_avg
    FROM employees GROUP BY department_id
)
SELECT e.first_name, e.salary, da.dept_avg
FROM employees e
JOIN dept_averages da ON e.department_id = da.department_id;
