# Module 01 — SQL Basics

> Master the foundational syntax that every SQL interview question is built on.

---

## Learning Objectives

By the end of this module you will be able to:
- Write correct SELECT statements with filtering, sorting, and grouping
- Understand how the SQL engine *logically* processes a query (execution order)
- Handle NULLs correctly — the #1 source of wrong answers in interviews
- Distinguish WHERE vs HAVING and know when each is tested

---

## 🎯 Interviewer Lens

Interviewers test basics to filter candidates who "know SQL syntax" from those who understand how SQL *thinks*. The traps are:

1. **Logical execution order** — writing a WHERE that filters an alias defined in SELECT (runtime error)
2. **NULL arithmetic** — `NULL + 5 = NULL`, `NULL = NULL` is FALSE
3. **HAVING vs WHERE** — WHERE filters rows before grouping; HAVING filters groups after
4. **COUNT(*) vs COUNT(col)** — COUNT(col) ignores NULLs; COUNT(*) counts all rows

---

## SQL Execution Order

This is one of the most tested fundamentals. SQL is *written* in one order but *executed* in another:

```
Execution Order:        Written Order:
1. FROM                 1. SELECT
2. JOIN                 2. FROM
3. WHERE                3. WHERE
4. GROUP BY             4. GROUP BY
5. HAVING               5. HAVING
6. SELECT               6. ORDER BY
7. DISTINCT             7. LIMIT
8. ORDER BY
9. LIMIT / OFFSET
```

**Why this matters in interviews:**
```sql
-- This FAILS — you cannot use a SELECT alias in WHERE
SELECT salary * 1.1 AS new_salary
FROM employees
WHERE new_salary > 50000;   -- ERROR: column "new_salary" does not exist

-- This WORKS — alias used in ORDER BY (evaluated after SELECT)
SELECT salary * 1.1 AS new_salary
FROM employees
ORDER BY new_salary DESC;
```

---

## Core Syntax Reference

### SELECT and FROM

```sql
-- All columns (avoid in production, use in quick exploration)
SELECT * FROM employees;

-- Specific columns with aliases
SELECT
    employee_id,
    first_name || ' ' || last_name AS full_name,
    salary,
    hire_date
FROM employees;

-- Computed columns
SELECT
    product_name,
    price,
    price * 0.9 AS discounted_price,
    ROUND(price * 0.9, 2) AS discounted_price_rounded
FROM products;
```

### WHERE — Filtering Rows

```sql
-- Comparison operators
SELECT * FROM employees WHERE salary > 70000;
SELECT * FROM employees WHERE department_id = 3;
SELECT * FROM employees WHERE hire_date >= '2022-01-01';

-- Range
SELECT * FROM employees WHERE salary BETWEEN 50000 AND 100000;

-- List membership
SELECT * FROM employees WHERE department_id IN (1, 3, 5);
SELECT * FROM employees WHERE department_id NOT IN (2, 4);

-- Pattern matching
SELECT * FROM employees WHERE last_name LIKE 'Smi%';   -- starts with Smi
SELECT * FROM employees WHERE email LIKE '%@gmail.com'; -- ends with @gmail.com
SELECT * FROM employees WHERE phone LIKE '___-____';    -- _ matches exactly one char

-- NULL checks (NEVER use = NULL)
SELECT * FROM employees WHERE manager_id IS NULL;       -- top-level managers
SELECT * FROM employees WHERE commission IS NOT NULL;   -- has commission

-- Combining conditions
SELECT * FROM employees
WHERE department_id = 2
  AND salary > 60000
  AND hire_date BETWEEN '2020-01-01' AND '2023-12-31';
```

### ORDER BY — Sorting Results

```sql
-- Single column
SELECT * FROM employees ORDER BY salary DESC;

-- Multiple columns (sort by dept first, then salary within dept)
SELECT * FROM employees
ORDER BY department_id ASC, salary DESC;

-- NULLs sort last by default in PostgreSQL; first in MySQL
-- Explicit control:
SELECT * FROM employees ORDER BY commission DESC NULLS LAST;
SELECT * FROM employees ORDER BY commission ASC NULLS FIRST;

-- By position (avoid — fragile if column order changes)
SELECT name, salary FROM employees ORDER BY 2 DESC;
```

### GROUP BY — Aggregating Rows

```sql
-- Count employees per department
SELECT
    department_id,
    COUNT(*) AS employee_count,
    AVG(salary) AS avg_salary,
    MAX(salary) AS max_salary,
    MIN(salary) AS min_salary,
    SUM(salary) AS total_salary
FROM employees
GROUP BY department_id;

-- Multiple grouping columns
SELECT
    department_id,
    job_title,
    COUNT(*) AS headcount,
    AVG(salary) AS avg_salary
FROM employees
GROUP BY department_id, job_title
ORDER BY department_id, avg_salary DESC;
```

### HAVING — Filtering Groups

```sql
-- Departments with more than 5 employees
SELECT
    department_id,
    COUNT(*) AS employee_count
FROM employees
GROUP BY department_id
HAVING COUNT(*) > 5;

-- Departments where avg salary exceeds 70k AND have at least 3 employees
SELECT
    department_id,
    COUNT(*) AS headcount,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department_id
HAVING COUNT(*) >= 3
   AND AVG(salary) > 70000
ORDER BY avg_salary DESC;
```

### DISTINCT — Unique Values

```sql
-- Unique job titles
SELECT DISTINCT job_title FROM employees ORDER BY job_title;

-- Unique combinations
SELECT DISTINCT department_id, job_title FROM employees ORDER BY 1, 2;

-- COUNT(DISTINCT ...) — a very common interview pattern
SELECT
    department_id,
    COUNT(DISTINCT job_title) AS unique_roles
FROM employees
GROUP BY department_id;
```

### LIMIT and OFFSET — Pagination

```sql
-- First 10 results
SELECT * FROM products ORDER BY price DESC LIMIT 10;

-- Page 3 with 10 per page (offset = (page-1) * page_size)
SELECT * FROM products ORDER BY product_id LIMIT 10 OFFSET 20;
```

---

## NULL Handling — Interview Traps

```sql
-- NULL arithmetic always returns NULL
SELECT NULL + 10;        -- NULL
SELECT NULL * 0;         -- NULL (NOT 0!)
SELECT NULL || 'hello';  -- NULL in PostgreSQL (use COALESCE)

-- NULL comparisons are never TRUE or FALSE — they're UNKNOWN
SELECT * FROM employees WHERE commission = NULL;    -- WRONG, returns 0 rows
SELECT * FROM employees WHERE commission IS NULL;   -- CORRECT

-- COALESCE: return first non-null value
SELECT
    name,
    COALESCE(commission, 0) AS commission  -- treat NULL as 0
FROM employees;

-- NULLIF: return NULL if two values are equal (prevents division by zero)
SELECT total_sales / NULLIF(num_orders, 0) AS avg_order_value
FROM sales_summary;

-- NVL (Oracle) / IFNULL (MySQL) — same idea as COALESCE but 2-arg only
SELECT IFNULL(commission, 0) FROM employees;  -- MySQL
```

---

## CASE Expressions

```sql
-- Simple CASE
SELECT
    name,
    salary,
    CASE
        WHEN salary < 50000 THEN 'Junior'
        WHEN salary < 80000 THEN 'Mid'
        WHEN salary < 120000 THEN 'Senior'
        ELSE 'Principal'
    END AS salary_band
FROM employees;

-- CASE inside aggregation (extremely common in interviews)
SELECT
    department_id,
    COUNT(*) AS total,
    COUNT(CASE WHEN salary > 80000 THEN 1 END) AS high_earners,
    COUNT(CASE WHEN gender = 'F' THEN 1 END) AS female_count,
    ROUND(
        100.0 * COUNT(CASE WHEN gender = 'F' THEN 1 END) / COUNT(*), 1
    ) AS female_pct
FROM employees
GROUP BY department_id;
```

---

## Common Aggregate Functions

| Function | Ignores NULLs? | Notes |
|----------|---------------|-------|
| `COUNT(*)` | No | Counts all rows including NULLs |
| `COUNT(col)` | Yes | Counts non-NULL values |
| `COUNT(DISTINCT col)` | Yes | Counts unique non-NULL values |
| `SUM(col)` | Yes | Returns NULL if all values are NULL |
| `AVG(col)` | Yes | Returns NULL if all values are NULL |
| `MAX(col)` | Yes | Works on numbers, strings, dates |
| `MIN(col)` | Yes | Works on numbers, strings, dates |

---

## Practice Problems

Work through these before moving to Module 02:

1. **[Easy]** Find all employees hired after Jan 1, 2021, sorted by hire date descending → [solution](../../problems/easy/001_filter_and_sort.md)
2. **[Easy]** Count the number of employees in each department → [solution](../../problems/easy/002_basic_group_by.md)
3. **[Easy]** Find departments where the average salary is above the company average → [solution](../../problems/easy/003_having_avg.md)
4. **[Medium]** Show salary bands (Junior/Mid/Senior) and count per band per department → [solution](../../problems/medium/001_case_aggregation.md)

---

## Interview Insights

- **"What's wrong with this query?"** — spot the WHERE-on-alias bug or missing GROUP BY column
- **"How would you handle NULLs here?"** — answer with COALESCE, IS NULL checks, NULLIF for division
- **Execution order** is asked at both junior and senior levels; memorize FROM → WHERE → GROUP BY → HAVING → SELECT → ORDER BY → LIMIT
- `COUNT(DISTINCT col)` is extremely common in analytics interviews — know it cold
