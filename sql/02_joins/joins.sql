-- =============================================================================
-- Module 02: Joins — Runnable Examples
-- Database: PostgreSQL 16
-- =============================================================================

-- Schema setup
CREATE TABLE IF NOT EXISTS customers (
    customer_id   SERIAL PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    email         VARCHAR(100),
    city          VARCHAR(50),
    joined_date   DATE
);

CREATE TABLE IF NOT EXISTS orders (
    order_id    SERIAL PRIMARY KEY,
    customer_id INT REFERENCES customers(customer_id),
    order_date  DATE NOT NULL,
    total_amount NUMERIC(10,2),
    status      VARCHAR(20) DEFAULT 'pending'
);

CREATE TABLE IF NOT EXISTS products (
    product_id   SERIAL PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category     VARCHAR(50),
    price        NUMERIC(10,2),
    stock        INT DEFAULT 0
);

CREATE TABLE IF NOT EXISTS order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id      INT REFERENCES orders(order_id),
    product_id    INT REFERENCES products(product_id),
    quantity      INT NOT NULL,
    unit_price    NUMERIC(10,2)
);

CREATE TABLE IF NOT EXISTS salary_grades (
    grade_id   SERIAL PRIMARY KEY,
    grade_name VARCHAR(10),
    min_salary NUMERIC(10,2),
    max_salary NUMERIC(10,2)
);

-- Seed data
INSERT INTO customers (customer_name, email, city, joined_date) VALUES
    ('Alice Cooper',   'alice@mail.com',  'New York',    '2021-03-10'),
    ('Bob Martin',     'bob@mail.com',    'Chicago',     '2020-07-22'),
    ('Carol White',    'carol@mail.com',  'Los Angeles', '2022-01-05'),
    ('Dave Green',     'dave@mail.com',   'New York',    '2019-11-15'),
    ('Eve Black',      'eve@mail.com',    'Chicago',     '2023-06-01'),  -- never ordered
    ('Frank Blue',     'frank@mail.com',  'Seattle',     '2023-09-12');  -- never ordered

INSERT INTO products (product_name, category, price, stock) VALUES
    ('Laptop Pro',     'Electronics', 1299.99, 50),
    ('Wireless Mouse', 'Electronics',   29.99, 200),
    ('Office Chair',   'Furniture',    349.99, 30),
    ('Standing Desk',  'Furniture',    499.99, 15),
    ('USB-C Hub',      'Electronics',   49.99, 150),
    ('Monitor 27"',    'Electronics',  399.99, 40),
    ('Unused Product', 'Electronics',   99.99, 10); -- never sold

INSERT INTO orders (customer_id, order_date, total_amount, status) VALUES
    (1, '2023-02-14', 1329.98, 'completed'),
    (1, '2024-01-10',   49.99, 'completed'),
    (2, '2023-11-25',  349.99, 'completed'),
    (3, '2024-03-08',  399.99, 'pending'),
    (4, '2023-06-30',  529.98, 'completed'),
    (4, '2024-02-20',   29.99, 'completed');

INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
    (1, 1, 1, 1299.99), (1, 2, 1, 29.99),
    (2, 5, 1, 49.99),
    (3, 3, 1, 349.99),
    (4, 6, 1, 399.99),
    (5, 1, 1, 1299.99), (5, 2, 1, 29.99), (5, 5, 1, 49.99),
    (6, 2, 1, 29.99);

INSERT INTO salary_grades (grade_name, min_salary, max_salary) VALUES
    ('Grade 1', 0,      59999.99),
    ('Grade 2', 60000,  79999.99),
    ('Grade 3', 80000,  99999.99),
    ('Grade 4', 100000, 149999.99),
    ('Grade 5', 150000, 999999.99);

-- =============================================================================
-- INNER JOIN
-- =============================================================================

-- Orders with customer names (only orders that have a customer match)
SELECT
    o.order_id,
    c.customer_name,
    o.order_date,
    o.total_amount
FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id
ORDER BY o.order_date DESC;

-- Three-table join: order line items with product and customer info
SELECT
    c.customer_name,
    p.product_name,
    oi.quantity,
    oi.unit_price,
    oi.quantity * oi.unit_price AS line_total
FROM orders o
JOIN customers c   ON o.customer_id  = c.customer_id
JOIN order_items oi ON o.order_id    = oi.order_id
JOIN products p    ON oi.product_id  = p.product_id
ORDER BY c.customer_name, o.order_id;

-- =============================================================================
-- LEFT JOIN — key interview patterns
-- =============================================================================

-- All customers with their order count (0 for non-buyers)
SELECT
    c.customer_id,
    c.customer_name,
    c.city,
    COUNT(o.order_id) AS order_count,
    COALESCE(SUM(o.total_amount), 0) AS lifetime_value
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.customer_name, c.city
ORDER BY lifetime_value DESC;

-- Anti-join: customers who have NEVER placed an order
SELECT
    c.customer_id,
    c.customer_name,
    c.joined_date
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;

-- Products that have NEVER been sold (anti-join)
SELECT
    p.product_id,
    p.product_name,
    p.price,
    p.stock
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
WHERE oi.order_item_id IS NULL;

-- =============================================================================
-- SELF JOIN — employee manager hierarchy
-- =============================================================================

-- Employee with their manager's name
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.job_title,
    e.salary,
    COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id
ORDER BY e.department_id, e.salary DESC;

-- Employees who earn MORE than their manager (classic interview question)
SELECT
    e.first_name || ' ' || e.last_name AS employee,
    e.salary                            AS emp_salary,
    m.first_name || ' ' || m.last_name AS manager,
    m.salary                            AS mgr_salary,
    e.salary - m.salary                 AS salary_difference
FROM employees e
JOIN employees m ON e.manager_id = m.employee_id
WHERE e.salary > m.salary
ORDER BY salary_difference DESC;

-- =============================================================================
-- FULL OUTER JOIN
-- =============================================================================

-- All employees + all departments, matched where possible
SELECT
    e.first_name,
    e.last_name,
    COALESCE(d.department_name, 'Unassigned')   AS department,
    COALESCE(e.salary::TEXT, 'N/A')             AS salary
FROM employees e
FULL OUTER JOIN departments d ON e.department_id = d.department_id
ORDER BY department, e.last_name;

-- =============================================================================
-- CROSS JOIN — intentional Cartesian product
-- =============================================================================

-- All possible department × month combinations (for reporting scaffolding)
SELECT
    d.department_name,
    m.month_num,
    TO_CHAR(DATE '2024-01-01' + INTERVAL '1 month' * (m.month_num - 1), 'Month') AS month_name
FROM departments d
CROSS JOIN (SELECT generate_series(1, 12) AS month_num) m
ORDER BY d.department_name, m.month_num;

-- =============================================================================
-- Non-equi join — salary grade assignment
-- =============================================================================

SELECT
    e.first_name,
    e.last_name,
    e.salary,
    sg.grade_name
FROM employees e
JOIN salary_grades sg ON e.salary BETWEEN sg.min_salary AND sg.max_salary
ORDER BY e.salary DESC;

-- =============================================================================
-- Interview classic: ordered in 2023 but NOT in 2024
-- =============================================================================

SELECT DISTINCT c.customer_name
FROM customers c
JOIN orders o23 ON c.customer_id = o23.customer_id
    AND o23.order_date BETWEEN '2023-01-01' AND '2023-12-31'
LEFT JOIN orders o24 ON c.customer_id = o24.customer_id
    AND o24.order_date BETWEEN '2024-01-01' AND '2024-12-31'
WHERE o24.order_id IS NULL;

-- Cleanup
-- DROP TABLE IF EXISTS order_items, orders, products, customers, salary_grades CASCADE;
