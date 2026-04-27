-- =============================================================================
-- Module 01: SQL Basics — Runnable Examples
-- Database: PostgreSQL 16 (syntax compatible with MySQL 8 where noted)
-- =============================================================================

-- Setup: create a sample employees table to practice with
CREATE TABLE IF NOT EXISTS departments (
    department_id   SERIAL PRIMARY KEY,
    department_name VARCHAR(100) NOT NULL,
    location        VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS employees (
    employee_id   SERIAL PRIMARY KEY,
    first_name    VARCHAR(50) NOT NULL,
    last_name     VARCHAR(50) NOT NULL,
    email         VARCHAR(100) UNIQUE,
    phone         VARCHAR(20),
    hire_date     DATE NOT NULL,
    job_title     VARCHAR(100),
    salary        NUMERIC(10, 2),
    commission    NUMERIC(10, 2),   -- nullable: not all employees have commission
    department_id INT REFERENCES departments(department_id),
    manager_id    INT REFERENCES employees(employee_id),
    gender        CHAR(1) CHECK (gender IN ('M', 'F', 'O'))
);

-- Seed data
INSERT INTO departments (department_name, location) VALUES
    ('Engineering',  'New York'),
    ('Marketing',    'Chicago'),
    ('Sales',        'Los Angeles'),
    ('HR',           'New York'),
    ('Finance',      'Chicago');

INSERT INTO employees (first_name, last_name, email, hire_date, job_title, salary, commission, department_id, gender) VALUES
    ('Alice',   'Johnson',  'alice@co.com',   '2019-03-15', 'Senior Engineer',   95000,  NULL,    1, 'F'),
    ('Bob',     'Smith',    'bob@co.com',     '2020-07-01', 'Engineer',          72000,  NULL,    1, 'M'),
    ('Carol',   'Davis',    'carol@co.com',   '2021-01-10', 'Junior Engineer',   58000,  NULL,    1, 'F'),
    ('Dave',    'Wilson',   'dave@co.com',    '2022-05-20', 'Engineer',          68000,  NULL,    1, 'M'),
    ('Eve',     'Martinez', 'eve@co.com',     '2018-11-02', 'Marketing Manager', 88000,  5000,    2, 'F'),
    ('Frank',   'Lee',      'frank@co.com',   '2023-02-14', 'Marketing Analyst', 62000,  2000,    2, 'M'),
    ('Grace',   'Taylor',   'grace@co.com',   '2020-09-30', 'Sales Rep',         54000,  8000,    3, 'F'),
    ('Henry',   'Anderson', 'henry@co.com',   '2021-06-15', 'Sales Rep',         54000,  6500,    3, 'M'),
    ('Irene',   'Thomas',   'irene@co.com',   '2019-04-22', 'Sales Manager',     82000,  12000,   3, 'F'),
    ('Jack',    'Jackson',  'jack@co.com',    '2023-08-01', 'HR Specialist',     55000,  NULL,    4, 'M'),
    ('Kate',    'White',    'kate@co.com',    '2020-12-01', 'HR Manager',        78000,  NULL,    4, 'F'),
    ('Liam',    'Harris',   'liam@co.com',    '2017-06-10', 'CFO',               145000, NULL,    5, 'M'),
    ('Mia',     'Clark',    'mia@co.com',     '2022-03-08', 'Financial Analyst', 71000,  NULL,    5, 'F'),
    ('Noah',    'Lewis',    'noah@co.com',    '2021-11-19', 'Financial Analyst', 69000,  NULL,    5, 'M');

-- =============================================================================
-- 1. Basic SELECT
-- =============================================================================

-- All columns (fine for exploration)
SELECT * FROM employees;

-- Specific columns with computed values
SELECT
    employee_id,
    first_name || ' ' || last_name AS full_name,
    salary,
    ROUND(salary * 0.1, 2) AS bonus_estimate
FROM employees;

-- =============================================================================
-- 2. WHERE — Filtering
-- =============================================================================

-- Single condition
SELECT first_name, last_name, salary
FROM employees
WHERE salary > 80000;

-- Range (inclusive on both ends)
SELECT first_name, last_name, salary
FROM employees
WHERE salary BETWEEN 60000 AND 90000;

-- IN list
SELECT first_name, last_name, department_id
FROM employees
WHERE department_id IN (1, 3);

-- Pattern match — employees whose last name starts with 'J'
SELECT first_name, last_name
FROM employees
WHERE last_name LIKE 'J%';

-- NULL check — employees WITHOUT a commission
SELECT first_name, last_name, commission
FROM employees
WHERE commission IS NULL;

-- NULL check — employees WITH a commission
SELECT first_name, last_name, commission
FROM employees
WHERE commission IS NOT NULL
ORDER BY commission DESC;

-- Compound condition
SELECT first_name, last_name, department_id, salary
FROM employees
WHERE department_id = 1
  AND salary >= 70000
  AND hire_date >= '2020-01-01';

-- =============================================================================
-- 3. ORDER BY
-- =============================================================================

-- Simple descending
SELECT first_name, last_name, salary
FROM employees
ORDER BY salary DESC;

-- Multi-column: department first, then salary within department
SELECT department_id, first_name, last_name, salary
FROM employees
ORDER BY department_id ASC, salary DESC;

-- NULLs last (commission IS NULL for many employees)
SELECT first_name, last_name, commission
FROM employees
ORDER BY commission DESC NULLS LAST;

-- =============================================================================
-- 4. GROUP BY + Aggregates
-- =============================================================================

-- Headcount and salary stats per department
SELECT
    department_id,
    COUNT(*)                            AS headcount,
    MIN(salary)                         AS min_salary,
    MAX(salary)                         AS max_salary,
    ROUND(AVG(salary), 2)               AS avg_salary,
    SUM(salary)                         AS total_payroll
FROM employees
GROUP BY department_id
ORDER BY total_payroll DESC;

-- COUNT(*) vs COUNT(col) — demonstrates NULL handling
SELECT
    COUNT(*)           AS total_rows,          -- 14
    COUNT(commission)  AS has_commission,       -- only non-NULL commissions
    COUNT(DISTINCT job_title) AS unique_titles  -- distinct job titles
FROM employees;

-- =============================================================================
-- 5. HAVING — Filter after grouping
-- =============================================================================

-- Departments with average salary above 70k
SELECT
    department_id,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department_id
HAVING AVG(salary) > 70000
ORDER BY avg_salary DESC;

-- Departments with more than 3 employees AND avg salary > 65k
SELECT
    department_id,
    COUNT(*) AS headcount,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department_id
HAVING COUNT(*) > 3
   AND AVG(salary) > 65000;

-- =============================================================================
-- 6. DISTINCT
-- =============================================================================

-- Unique job titles
SELECT DISTINCT job_title FROM employees ORDER BY job_title;

-- Unique dept+gender combinations
SELECT DISTINCT department_id, gender
FROM employees
ORDER BY department_id, gender;

-- =============================================================================
-- 7. CASE expressions
-- =============================================================================

-- Salary band labels
SELECT
    first_name,
    last_name,
    salary,
    CASE
        WHEN salary < 60000  THEN 'Junior'
        WHEN salary < 80000  THEN 'Mid'
        WHEN salary < 110000 THEN 'Senior'
        ELSE 'Executive'
    END AS level
FROM employees
ORDER BY salary DESC;

-- Conditional aggregation — count per band per department
SELECT
    department_id,
    COUNT(*) AS total,
    COUNT(CASE WHEN salary < 60000 THEN 1 END)  AS junior_count,
    COUNT(CASE WHEN salary BETWEEN 60000 AND 89999 THEN 1 END) AS mid_count,
    COUNT(CASE WHEN salary >= 90000 THEN 1 END)  AS senior_count
FROM employees
GROUP BY department_id
ORDER BY department_id;

-- =============================================================================
-- 8. NULL handling
-- =============================================================================

-- COALESCE: treat NULL commission as 0 for total comp calculation
SELECT
    first_name,
    last_name,
    salary,
    COALESCE(commission, 0) AS commission,
    salary + COALESCE(commission, 0) AS total_comp
FROM employees
ORDER BY total_comp DESC;

-- NULLIF: avoid division by zero
SELECT
    department_id,
    SUM(commission) AS total_commission,
    COUNT(*) AS headcount,
    SUM(commission) / NULLIF(COUNT(commission), 0) AS avg_commission_among_earners
FROM employees
GROUP BY department_id;

-- =============================================================================
-- 9. LIMIT and OFFSET
-- =============================================================================

-- Top 5 earners
SELECT first_name, last_name, salary
FROM employees
ORDER BY salary DESC
LIMIT 5;

-- Page 2 (rows 6–10)
SELECT first_name, last_name, salary
FROM employees
ORDER BY salary DESC
LIMIT 5 OFFSET 5;

-- Cleanup (uncomment to remove test tables)
-- DROP TABLE IF EXISTS employees CASCADE;
-- DROP TABLE IF EXISTS departments CASCADE;
