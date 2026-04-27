# Module 03 — Aggregations

> Aggregations power every analytics query. Master GROUP BY, conditional counting, and rollups.

---

## Learning Objectives

- Write complex multi-level GROUP BY queries confidently
- Use conditional aggregation (CASE inside COUNT/SUM) — a top interview pattern
- Apply ROLLUP and CUBE for subtotals and cross-tabulations
- Understand when to filter with WHERE vs HAVING

---

## 🎯 Interviewer Lens

Aggregation questions test whether you can answer *"how many / how much / what percentage"* questions from raw data. At senior level, interviewers look for:

1. **Conditional aggregation** — computing multiple metrics in one pass
2. **Percentage calculations** — knowing to use `NULLIF` to avoid divide-by-zero
3. **Running totals vs point-in-time totals** — choosing between GROUP BY and window functions
4. **NULL awareness** — AVG ignores NULLs, which can skew results if you don't notice

---

## Core Aggregate Functions

### COUNT — Counting Rows and Values

```sql
SELECT
    COUNT(*)                   AS total_rows,       -- all rows including NULLs
    COUNT(manager_id)          AS has_manager,      -- non-NULL manager_id only
    COUNT(DISTINCT department_id) AS num_departments -- unique departments
FROM employees;
```

### SUM and AVG

```sql
SELECT
    department_id,
    SUM(salary)              AS total_payroll,
    AVG(salary)              AS avg_salary,          -- ignores NULLs
    SUM(salary) / COUNT(*)   AS avg_salary_manual,   -- includes NULL salaries as 0!
    ROUND(AVG(salary), 2)    AS avg_salary_rounded
FROM employees
GROUP BY department_id;
```

**Trap:** `AVG(salary)` vs `SUM(salary)/COUNT(*)` give different results when salary has NULLs.

### MIN and MAX

```sql
SELECT
    department_id,
    MIN(hire_date)  AS earliest_hire,
    MAX(hire_date)  AS latest_hire,
    MAX(salary) - MIN(salary) AS salary_spread
FROM employees
GROUP BY department_id;
```

---

## Conditional Aggregation — The Power Pattern

Compute multiple metrics in a single GROUP BY scan. Interviewers love this.

```sql
-- Gender breakdown per department in one query
SELECT
    d.department_name,
    COUNT(*)                                            AS total,
    COUNT(CASE WHEN e.gender = 'M' THEN 1 END)         AS male_count,
    COUNT(CASE WHEN e.gender = 'F' THEN 1 END)         AS female_count,
    ROUND(
        100.0 * COUNT(CASE WHEN e.gender = 'F' THEN 1 END)
              / NULLIF(COUNT(*), 0),
        1
    )                                                   AS female_pct
FROM employees e
JOIN departments d ON e.department_id = d.department_id
GROUP BY d.department_name
ORDER BY total DESC;
```

```sql
-- Order status breakdown per customer
SELECT
    customer_id,
    COUNT(*)                                             AS total_orders,
    COUNT(CASE WHEN status = 'completed' THEN 1 END)    AS completed,
    COUNT(CASE WHEN status = 'pending'   THEN 1 END)    AS pending,
    COUNT(CASE WHEN status = 'cancelled' THEN 1 END)    AS cancelled,
    SUM(CASE WHEN status = 'completed' THEN total_amount ELSE 0 END) AS completed_revenue
FROM orders
GROUP BY customer_id
ORDER BY total_orders DESC;
```

```sql
-- Alternative with FILTER (PostgreSQL-specific, cleaner syntax)
SELECT
    department_id,
    COUNT(*)                              AS total,
    COUNT(*) FILTER (WHERE gender = 'F') AS female_count,
    AVG(salary) FILTER (WHERE salary > 60000) AS avg_senior_salary
FROM employees
GROUP BY department_id;
```

---

## HAVING — Filtering Aggregated Results

```sql
-- Departments with > 3 employees and avg salary > 65k
SELECT
    department_id,
    COUNT(*)          AS headcount,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department_id
HAVING COUNT(*) > 3
   AND AVG(salary) > 65000;

-- Products sold more than 100 units in total
SELECT
    product_id,
    SUM(quantity) AS total_sold
FROM order_items
GROUP BY product_id
HAVING SUM(quantity) > 100
ORDER BY total_sold DESC;
```

**Rule:** Use WHERE to filter individual rows *before* grouping. Use HAVING to filter groups *after* aggregation.

---

## Multi-Level Grouping

```sql
-- Revenue by year and month
SELECT
    EXTRACT(YEAR FROM order_date)  AS year,
    EXTRACT(MONTH FROM order_date) AS month,
    COUNT(*)                       AS order_count,
    SUM(total_amount)              AS revenue
FROM orders
GROUP BY 1, 2    -- GROUP BY position references SELECT columns
ORDER BY 1, 2;
```

```sql
-- Avg salary by department and job title (two-level grouping)
SELECT
    department_id,
    job_title,
    COUNT(*)                  AS headcount,
    ROUND(AVG(salary), 2)     AS avg_salary
FROM employees
GROUP BY department_id, job_title
ORDER BY department_id, avg_salary DESC;
```

---

## ROLLUP — Subtotals and Grand Total

ROLLUP generates hierarchical subtotals. Perfect for reporting queries.

```sql
-- Sales by department with department subtotals and grand total
SELECT
    COALESCE(department_name, '** ALL DEPARTMENTS **') AS dept,
    COALESCE(job_title, '** ALL TITLES **')            AS title,
    COUNT(*)                                           AS headcount,
    SUM(salary)                                        AS total_salary
FROM employees e
JOIN departments d ON e.department_id = d.department_id
GROUP BY ROLLUP (department_name, job_title)
ORDER BY dept NULLS LAST, title NULLS LAST;
```

**GROUPING() function:** Returns 1 for synthetic NULL rows (the rollup totals), 0 for real values.

```sql
SELECT
    CASE WHEN GROUPING(department_name) = 1 THEN 'TOTAL' ELSE department_name END AS dept,
    COUNT(*) AS headcount,
    SUM(salary) AS payroll
FROM employees e
JOIN departments d ON e.department_id = d.department_id
GROUP BY ROLLUP (department_name);
```

---

## CUBE — Cross-Tabulation Totals

CUBE generates subtotals for every combination of dimensions:

```sql
SELECT
    department_id,
    gender,
    COUNT(*)          AS headcount,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY CUBE (department_id, gender)
ORDER BY department_id NULLS LAST, gender NULLS LAST;
```

---

## Comparison Pattern: Period-over-Period

A top interview pattern for analytics roles:

```sql
-- Monthly revenue with month-over-month comparison
SELECT
    TO_CHAR(order_date, 'YYYY-MM') AS month,
    COUNT(*)                        AS orders,
    SUM(total_amount)               AS revenue,
    SUM(total_amount) - LAG(SUM(total_amount)) OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM'))
                                    AS revenue_delta
FROM orders
WHERE order_date >= '2023-01-01'
GROUP BY TO_CHAR(order_date, 'YYYY-MM')
ORDER BY month;
```

*(Full window function details in Module 04)*

---

## Practice Problems

1. **[Easy]** Find total revenue and order count per month for 2024 → [solution](../../problems/easy/005_monthly_revenue.md)
2. **[Medium]** Show % of orders per status per customer (pivot-style) → [solution](../../problems/medium/004_conditional_aggregation_pct.md)
3. **[Medium]** Which products generated more revenue than average? → [solution](../../problems/medium/005_product_revenue_vs_avg.md)
4. **[Hard]** Produce a sales report with department subtotals and grand total using ROLLUP → [solution](../../problems/hard/002_rollup_report.md)

---

## Interview Insights

- **"Show me N metrics in one query"** — that's conditional aggregation with CASE
- **Percentage trap:** `100 * COUNT(female) / COUNT(*)` — integer division! Cast to float: `100.0 * ...`
- **HAVING on alias:** `HAVING avg_salary > 50000` fails in some dialects (PostgreSQL allows it, MySQL doesn't). Use `HAVING AVG(salary) > 50000` to be safe
- **Empty groups:** If you want departments with 0 employees to show up, start from `departments` and LEFT JOIN `employees`
- **GROUP BY all non-aggregated columns** — this is the most common SQL error at junior level; every column in SELECT that isn't inside an aggregate function must be in GROUP BY
