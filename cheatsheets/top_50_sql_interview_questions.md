# Top 50 SQL Interview Questions

> The 50 most frequently asked SQL questions across FAANG, startups, and data-heavy companies. With model answers and key insights.

---

## Category Index

- [Basics & Filtering](#basics--filtering) — Q1–Q8
- [Joins](#joins) — Q9–Q17
- [Aggregations & GROUP BY](#aggregations--group-by) — Q18–Q24
- [Window Functions](#window-functions) — Q25–Q32
- [Advanced Patterns](#advanced-patterns) — Q33–Q40
- [Schema & Design](#schema--design) — Q41–Q45
- [Performance & Optimization](#performance--optimization) — Q46–Q50

---

## Basics & Filtering

### Q1. What is the difference between WHERE and HAVING?

**Answer:** WHERE filters individual rows *before* GROUP BY. HAVING filters aggregated groups *after* GROUP BY.

```sql
-- WHERE: applied before grouping (filters rows)
SELECT department_id, COUNT(*)
FROM employees
WHERE salary > 50000       -- filter individual employees
GROUP BY department_id;

-- HAVING: applied after grouping (filters groups)
SELECT department_id, COUNT(*)
FROM employees
GROUP BY department_id
HAVING COUNT(*) > 5;       -- filter departments with > 5 employees
```

**Can you use column aliases in HAVING?** In PostgreSQL, yes. In MySQL and SQL Server, no — use the expression directly.

---

### Q2. What is the difference between DELETE, TRUNCATE, and DROP?

| | DELETE | TRUNCATE | DROP |
|-|--------|---------|------|
| **What** | Removes rows | Removes all rows | Removes table + data |
| **WHERE clause** | Yes | No | No |
| **Rollback** | Yes (logged) | Depends (logged in PostgreSQL, not in MySQL) | No |
| **Triggers** | Yes | No | No |
| **Resets SERIAL** | No | Yes | Yes |
| **Speed** | Slow (row-by-row) | Fast | Instant |

---

### Q3. What happens when you add NULL to a number?

**Answer:** `NULL + anything = NULL`. NULL represents unknown, so any arithmetic with NULL produces NULL.

```sql
SELECT 5 + NULL;         -- NULL
SELECT NULL * 0;         -- NULL (not 0!)
SELECT NULL = NULL;      -- NULL (not TRUE!)
SELECT NULL IS NULL;     -- TRUE ✓
SELECT COALESCE(NULL, 0) + 5;  -- 5 ✓
```

---

### Q4. What is the difference between UNION and UNION ALL?

- `UNION`: combines result sets and removes duplicates (sorts internally to deduplicate — slower)
- `UNION ALL`: combines result sets including duplicates (no deduplication — faster)

```sql
-- Use UNION ALL unless you specifically need deduplication
SELECT product_id FROM current_products
UNION ALL
SELECT product_id FROM archived_products;
```

---

### Q5. Explain SQL execution order.

**Answer:** `FROM → JOIN → WHERE → GROUP BY → HAVING → SELECT → DISTINCT → ORDER BY → LIMIT`

**Key implication:** A SELECT alias cannot be used in WHERE because aliases are defined in the SELECT step, which runs after WHERE.

---

### Q6. Find all employees who don't have a manager.

```sql
SELECT employee_id, first_name, last_name
FROM employees
WHERE manager_id IS NULL;
-- NOT: WHERE manager_id = NULL (this returns 0 rows!)
```

---

### Q7. What is the difference between IN and EXISTS?

- `IN`: evaluates the entire subquery, builds a list, then checks membership
- `EXISTS`: stops at the first matching row (short-circuits) — more efficient for large subqueries

```sql
-- Prefer EXISTS for large subqueries
SELECT * FROM customers c
WHERE EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id);

-- NOT IN danger: if subquery returns any NULL, NOT IN returns 0 rows!
-- Safe alternative:
WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id);
```

---

### Q8. What does COALESCE do? Give a real use case.

**Answer:** Returns the first non-NULL argument. Used to replace NULLs with default values.

```sql
-- Replace NULL commission with 0 for total compensation
SELECT first_name, salary + COALESCE(commission, 0) AS total_comp FROM employees;

-- Multiple fallbacks
SELECT COALESCE(mobile_phone, work_phone, email, 'No contact info') AS contact FROM employees;
```

---

## Joins

### Q9. What are the different types of JOINs?

- **INNER JOIN:** Only rows matching the join condition in both tables
- **LEFT JOIN:** All rows from left table; NULLs for unmatched right rows
- **RIGHT JOIN:** All rows from right; NULLs for unmatched left rows
- **FULL OUTER JOIN:** All rows from both; NULLs where no match
- **CROSS JOIN:** Every row from left × every row from right (Cartesian product)
- **SELF JOIN:** A table joined to itself (hierarchies, pairs)

---

### Q10. Find customers who have never placed an order.

```sql
-- Method 1: LEFT JOIN anti-join (most common)
SELECT c.customer_id, c.customer_name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;

-- Method 2: NOT EXISTS (preferred when NULLs are possible)
SELECT customer_id, customer_name FROM customers c
WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id);
```

---

### Q11. Write a query to display each employee with their manager's name.

```sql
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name  AS employee,
    COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
-- LEFT JOIN: ensures employees with no manager (CEO) still appear
```

---

### Q12. Find employees who earn more than their manager.

```sql
SELECT
    e.first_name AS employee,
    e.salary     AS employee_salary,
    m.first_name AS manager,
    m.salary     AS manager_salary
FROM employees e
JOIN employees m ON e.manager_id = m.employee_id
WHERE e.salary > m.salary;
```

---

### Q13. What is the difference between LEFT JOIN and LEFT OUTER JOIN?

**Answer:** They are identical. `OUTER` is optional syntax. `LEFT JOIN` = `LEFT OUTER JOIN`.

---

### Q14. What is a Cartesian product and when is it dangerous?

**Answer:** A CROSS JOIN or a JOIN with no ON condition creates a Cartesian product: every row from table A paired with every row from table B (n × m rows). Dangerous: `FROM A, B` without a WHERE join condition is an accidental Cartesian product.

---

### Q15. Find products that were ordered in 2023 but NOT in 2024.

```sql
SELECT DISTINCT oi23.product_id
FROM order_items oi23
JOIN orders o23 ON oi23.order_id = o23.order_id AND EXTRACT(YEAR FROM o23.order_date) = 2023
LEFT JOIN (
    SELECT DISTINCT oi.product_id FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id AND EXTRACT(YEAR FROM o.order_date) = 2024
) sold_2024 ON oi23.product_id = sold_2024.product_id
WHERE sold_2024.product_id IS NULL;
```

---

### Q16. Write a query to find duplicate records in a table.

```sql
-- Find emails that appear more than once
SELECT email, COUNT(*) AS duplicates
FROM employees
GROUP BY email
HAVING COUNT(*) > 1;

-- Show all duplicate rows with identifying info
SELECT * FROM employees
WHERE email IN (
    SELECT email FROM employees GROUP BY email HAVING COUNT(*) > 1
)
ORDER BY email;
```

---

### Q17. Delete duplicate rows, keeping the one with the lowest ID.

```sql
DELETE FROM employees
WHERE employee_id NOT IN (
    SELECT MIN(employee_id)
    FROM employees
    GROUP BY email
);
```

---

## Aggregations & GROUP BY

### Q18. Find the department with the highest average salary.

```sql
SELECT department_id, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department_id
ORDER BY avg_salary DESC
LIMIT 1;
```

---

### Q19. Find the total revenue per product category.

```sql
SELECT
    p.category,
    SUM(oi.quantity * oi.unit_price) AS total_revenue
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.category
ORDER BY total_revenue DESC;
```

---

### Q20. What is wrong with this query? Fix it.

```sql
SELECT department_id, first_name, AVG(salary)
FROM employees
GROUP BY department_id;  -- ERROR!
```

**Answer:** `first_name` is not in GROUP BY and not inside an aggregate function. Every non-aggregated column in SELECT must appear in GROUP BY.

```sql
-- Fix 1: Add first_name to GROUP BY
SELECT department_id, first_name, AVG(salary)
FROM employees GROUP BY department_id, first_name;

-- Fix 2: Use a window function instead
SELECT department_id, first_name, AVG(salary) OVER (PARTITION BY department_id)
FROM employees;
```

---

### Q21. Find months where revenue decreased compared to the previous month.

```sql
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_date) AS month, SUM(total_amount) AS revenue
    FROM orders GROUP BY 1
)
SELECT month, revenue, LAG(revenue) OVER (ORDER BY month) AS prev_revenue
FROM monthly
WHERE revenue < LAG(revenue) OVER (ORDER BY month);  -- this doesn't work in WHERE!

-- Correct: wrap in subquery or CTE
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_date) AS month, SUM(total_amount) AS revenue
    FROM orders GROUP BY 1
),
with_lag AS (
    SELECT month, revenue, LAG(revenue) OVER (ORDER BY month) AS prev_revenue FROM monthly
)
SELECT month, revenue, prev_revenue FROM with_lag WHERE revenue < prev_revenue;
```

---

### Q22. What is the difference between COUNT(*) and COUNT(column)?

- `COUNT(*)`: counts ALL rows including NULLs
- `COUNT(column)`: counts only non-NULL values in that column
- `COUNT(DISTINCT column)`: counts unique non-NULL values

```sql
SELECT COUNT(*), COUNT(commission), COUNT(DISTINCT department_id) FROM employees;
-- If 14 employees, 5 have commission, 4 departments:
-- → 14, 5, 4
```

---

### Q23. Write a query to show the gender ratio per department.

```sql
SELECT
    department_id,
    COUNT(*) AS total,
    COUNT(CASE WHEN gender = 'M' THEN 1 END) AS male,
    COUNT(CASE WHEN gender = 'F' THEN 1 END) AS female,
    ROUND(100.0 * COUNT(CASE WHEN gender = 'F' THEN 1 END) / NULLIF(COUNT(*), 0), 1) AS female_pct
FROM employees
GROUP BY department_id;
```

---

### Q24. Find products whose total sales exceed the average product sales.

```sql
SELECT product_id, SUM(quantity * unit_price) AS product_revenue
FROM order_items
GROUP BY product_id
HAVING SUM(quantity * unit_price) > (
    SELECT AVG(product_total)
    FROM (
        SELECT SUM(quantity * unit_price) AS product_total
        FROM order_items GROUP BY product_id
    ) t
);
```

---

## Window Functions

### Q25. Find the top 3 earners in each department.

```sql
SELECT department_id, first_name, salary
FROM (
    SELECT department_id, first_name, salary,
           ROW_NUMBER() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rn
    FROM employees
) t WHERE rn <= 3;
```

---

### Q26. What is the difference between ROW_NUMBER, RANK, and DENSE_RANK?

Given salaries: 100, 100, 80:

| Function | Row 1 | Row 2 | Row 3 |
|----------|-------|-------|-------|
| ROW_NUMBER | 1 | 2 | 3 |
| RANK | 1 | 1 | 3 |
| DENSE_RANK | 1 | 1 | 2 |

- `ROW_NUMBER`: Always unique, ties broken arbitrarily
- `RANK`: Ties get same rank, gap after (1,1,3)
- `DENSE_RANK`: Ties get same rank, no gap (1,1,2)

---

### Q27. Write a query to find the second highest salary.

```sql
-- Method 1: DENSE_RANK (handles ties correctly)
SELECT DISTINCT salary FROM (
    SELECT salary, DENSE_RANK() OVER (ORDER BY salary DESC) AS rnk FROM employees
) t WHERE rnk = 2;

-- Method 2: Simple MAX with exclusion
SELECT MAX(salary) FROM employees WHERE salary < (SELECT MAX(salary) FROM employees);

-- Method 3: LIMIT/OFFSET (fragile with ties)
SELECT DISTINCT salary FROM employees ORDER BY salary DESC LIMIT 1 OFFSET 1;
```

---

### Q28. Calculate a running total of sales by date.

```sql
SELECT
    order_date,
    SUM(total_amount) AS daily_revenue,
    SUM(SUM(total_amount)) OVER (ORDER BY order_date) AS running_total
FROM orders
GROUP BY order_date
ORDER BY order_date;
```

---

### Q29. Compare each employee's salary to their department average.

```sql
SELECT
    first_name,
    department_id,
    salary,
    ROUND(AVG(salary) OVER (PARTITION BY department_id), 2) AS dept_avg,
    ROUND(salary - AVG(salary) OVER (PARTITION BY department_id), 2) AS diff
FROM employees
ORDER BY department_id, salary DESC;
```

---

### Q30. Calculate month-over-month revenue growth percentage.

```sql
WITH monthly AS (
    SELECT DATE_TRUNC('month', order_date) AS month, SUM(total_amount) AS revenue
    FROM orders GROUP BY 1
)
SELECT
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month) AS prev_revenue,
    ROUND(
        100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
              / NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1
    ) AS growth_pct
FROM monthly ORDER BY month;
```

---

### Q31. Find users who logged in for 3 or more consecutive days.

```sql
WITH numbered AS (
    SELECT user_id, login_date,
           ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date) AS rn
    FROM user_logins
),
grouped AS (
    SELECT user_id, login_date, login_date - (rn || ' days')::INTERVAL AS grp
    FROM numbered
)
SELECT user_id, MIN(login_date) AS streak_start, MAX(login_date) AS streak_end, COUNT(*) AS days
FROM grouped
GROUP BY user_id, grp
HAVING COUNT(*) >= 3;
```

---

### Q32. Assign customers to quartiles by lifetime spending.

```sql
SELECT customer_id, total_spent,
       NTILE(4) OVER (ORDER BY total_spent) AS quartile
FROM (
    SELECT customer_id, SUM(total_amount) AS total_spent FROM orders GROUP BY customer_id
) t;
```

---

## Advanced Patterns

### Q33. Write a recursive CTE to traverse an org chart.

```sql
WITH RECURSIVE org AS (
    SELECT employee_id, first_name, manager_id, 0 AS level
    FROM employees WHERE manager_id IS NULL
    UNION ALL
    SELECT e.employee_id, e.first_name, e.manager_id, o.level + 1
    FROM employees e JOIN org o ON e.manager_id = o.employee_id
)
SELECT REPEAT('  ', level) || first_name AS indented FROM org ORDER BY level, first_name;
```

---

### Q34. Pivot a table (rows to columns).

```sql
-- Sales by month as columns
SELECT
    product_id,
    SUM(CASE WHEN month = 1 THEN revenue END) AS jan,
    SUM(CASE WHEN month = 2 THEN revenue END) AS feb,
    SUM(CASE WHEN month = 3 THEN revenue END) AS mar
FROM monthly_product_sales
GROUP BY product_id;
```

---

### Q35. What is the gaps and islands problem? Solve it.

**Definition:** Detect consecutive sequences (islands) and missing values (gaps) in ordered data.

```sql
-- Find consecutive login streaks (islands)
WITH numbered AS (
    SELECT user_id, login_date,
           ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY login_date) AS rn
    FROM logins
)
SELECT user_id, MIN(login_date) AS start, MAX(login_date) AS end, COUNT(*) AS length
FROM (SELECT user_id, login_date, login_date - rn * INTERVAL '1 day' AS grp FROM numbered)
GROUP BY user_id, grp;
```

---

### Q36. Find pairs of employees in the same department with salaries within $10,000 of each other.

```sql
SELECT e1.first_name AS emp1, e2.first_name AS emp2, e1.department_id, ABS(e1.salary - e2.salary) AS diff
FROM employees e1
JOIN employees e2 ON e1.department_id = e2.department_id
                 AND e1.employee_id < e2.employee_id   -- avoid duplicates/self-pairs
                 AND ABS(e1.salary - e2.salary) <= 10000;
```

---

### Q37. Find the Nth highest salary without using LIMIT.

```sql
-- Nth highest salary (N=3 for third highest)
SELECT DISTINCT salary FROM employees e1
WHERE 2 = (SELECT COUNT(DISTINCT salary) FROM employees e2 WHERE e2.salary > e1.salary);
-- Change 2 to (N-1) for Nth highest
```

---

### Q38. Write a query to generate a date series for all days in 2024.

```sql
-- PostgreSQL
SELECT generate_series('2024-01-01'::DATE, '2024-12-31'::DATE, '1 day')::DATE AS dt;

-- Recursive CTE (database-agnostic)
WITH RECURSIVE dates AS (
    SELECT DATE '2024-01-01' AS dt
    UNION ALL
    SELECT dt + 1 FROM dates WHERE dt < DATE '2024-12-31'
)
SELECT dt FROM dates;
```

---

### Q39. Detect missing order IDs in a sequential series.

```sql
SELECT order_id + 1 AS gap_start, next_id - 1 AS gap_end
FROM (SELECT order_id, LEAD(order_id) OVER (ORDER BY order_id) AS next_id FROM orders) t
WHERE next_id > order_id + 1;
```

---

### Q40. What is the difference between RANK() and DENSE_RANK()? When would you use each?

- **RANK():** Use when you want natural sports-style ranking ("tied for 3rd, next is 5th")
- **DENSE_RANK():** Use when you want a count of distinct better-ranked items, or for top-N queries where you want to include all ties at the boundary

---

## Schema & Design

### Q41. What is normalization? When would you denormalize?

**Normalization:** Process of organizing a schema to reduce redundancy and eliminate anomalies (update, insert, delete anomalies). 1NF → 2NF → 3NF → BCNF.

**Denormalize when:** Read performance is critical and the joins are the bottleneck (analytics, dashboards, caching layers, data warehouses with star schemas).

---

### Q42. Explain foreign keys and the ON DELETE options.

```sql
ALTER TABLE orders ADD CONSTRAINT fk_customer
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
    ON DELETE CASCADE;      -- delete child orders when customer deleted
    -- ON DELETE RESTRICT   -- prevent deletion if child rows exist (default)
    -- ON DELETE SET NULL   -- set FK to NULL when parent deleted
    -- ON DELETE SET DEFAULT-- set FK to default value
```

---

### Q43. Design a schema for a simple library management system.

**Entities:** Books, Authors, Members, Loans, Copies

```sql
CREATE TABLE books (book_id SERIAL PRIMARY KEY, isbn VARCHAR(20) UNIQUE, title VARCHAR(200), genre VARCHAR(50));
CREATE TABLE authors (author_id SERIAL PRIMARY KEY, name VARCHAR(100));
CREATE TABLE book_authors (book_id INT REFERENCES books, author_id INT REFERENCES authors, PRIMARY KEY (book_id, author_id));
CREATE TABLE members (member_id SERIAL PRIMARY KEY, name VARCHAR(100), email VARCHAR(100) UNIQUE, joined_date DATE);
CREATE TABLE copies (copy_id SERIAL PRIMARY KEY, book_id INT REFERENCES books, condition VARCHAR(20));
CREATE TABLE loans (loan_id SERIAL PRIMARY KEY, copy_id INT REFERENCES copies, member_id INT REFERENCES members,
                    loan_date DATE, due_date DATE, return_date DATE);
```

---

### Q44. What is the difference between a primary key and a unique constraint?

| | Primary Key | Unique Constraint |
|-|------------|------------------|
| NULLs allowed | No | Yes (one NULL per column) |
| Per table | One only | Multiple allowed |
| Clustered index | Often (implementation-specific) | Non-clustered |
| FK target | Yes | Yes (in most databases) |

---

### Q45. When would you use a UUID vs a SERIAL/AUTO_INCREMENT primary key?

- **SERIAL:** Simple, sequential, small (4 bytes), easy to type, but reveals business info (order count)
- **UUID:** 16 bytes, globally unique (no coordination), safe for distributed systems, can be generated offline, but larger index, not sortable by default (use UUID v7 for sortable UUIDs)

---

## Performance & Optimization

### Q46. What is an index and how does a B-Tree index work?

**Answer:** An index is a separate data structure that maps column values to row locations, enabling fast lookups without full table scans. A B-Tree index is a balanced tree where leaves contain the indexed values and pointers to heap rows. Lookup is O(log n); range scan traverses leaves sequentially.

---

### Q47. When should you NOT add an index?

- Columns with very low cardinality (boolean, status with 2 values)
- Very small tables (< a few thousand rows — seq scan is faster)
- Columns never used in WHERE, JOIN, or ORDER BY
- Write-heavy tables where write overhead > read benefit
- Columns only used with leading wildcards (`LIKE '%suffix'`)

---

### Q48. What is a covering index?

**Answer:** An index that contains all columns needed by a query, enabling an Index Only Scan (never touches the heap). Created with `INCLUDE` in PostgreSQL:

```sql
CREATE INDEX idx_covering ON employees(department_id) INCLUDE (first_name, salary);
SELECT first_name, salary FROM employees WHERE department_id = 3;  -- Index Only Scan!
```

---

### Q49. How would you optimize a query that runs in 30 seconds?

1. Run `EXPLAIN ANALYZE` — identify the bottleneck node
2. Check for Seq Scan on large tables → add index on WHERE/JOIN columns
3. Check for row estimate mismatch → run `ANALYZE`
4. Replace `SELECT *` with specific columns
5. Replace correlated subquery with JOIN
6. Switch OFFSET pagination to keyset pagination
7. Check hash join `Batches > 1` → increase `work_mem`
8. Consider a materialized view if the query runs repeatedly with same result

---

### Q50. What is the N+1 query problem?

**Answer:** When code executes 1 query to get N records, then N separate queries for related data. Solution: eager loading with JOIN.

```sql
-- N+1: 1 query for orders, then 1 per order for customer (100 orders = 101 queries)

-- FIX: Single JOIN query
SELECT o.order_id, o.total_amount, c.customer_name
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_date >= '2024-01-01';
```
