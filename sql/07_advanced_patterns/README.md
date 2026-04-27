# Module 07 — Advanced SQL Patterns

> The hardest interview problems — gaps & islands, pivoting, top-N, and recursive graphs.

---

## Learning Objectives

- Solve gaps & islands problems with window functions
- Pivot data without built-in PIVOT syntax
- Implement top-N per group robustly
- Handle date series and missing period detection
- Solve graph connectivity problems with recursive CTEs

---

## 🎯 Interviewer Lens

Advanced patterns are asked at senior/staff level. They test:
1. Pattern recognition — can you identify that "consecutive" problems are gaps & islands?
2. Lateral thinking — pivoting is unnatural in SQL; interviewers want creative solutions
3. Recursive reasoning — can you trace a recursive CTE step by step?

---

## 1. Gaps & Islands

**Definition:** Find consecutive sequences (islands) in data, and detect missing values (gaps).

### Classic: Find consecutive active login streaks

```sql
-- Setup
CREATE TABLE user_logins (user_id INT, login_date DATE);

-- Problem: find each user's streak of consecutive daily logins
-- Strategy: if login_date - ROW_NUMBER() = constant for a streak, all rows belong together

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
        -- Subtracting rn from the date gives the same "group date" for consecutive days
        login_date - rn * INTERVAL '1 day' AS streak_group
    FROM numbered
)
SELECT
    user_id,
    MIN(login_date)        AS streak_start,
    MAX(login_date)        AS streak_end,
    COUNT(*)               AS streak_length
FROM grouped
GROUP BY user_id, streak_group
ORDER BY user_id, streak_start;
```

### Find Gaps — Missing Dates

```sql
-- Detect missing dates in a daily_sales table
WITH all_dates AS (
    SELECT generate_series(
        (SELECT MIN(sale_date) FROM daily_sales),
        (SELECT MAX(sale_date) FROM daily_sales),
        '1 day'::INTERVAL
    )::DATE AS dt
)
SELECT dt AS missing_date
FROM all_dates
WHERE dt NOT IN (SELECT sale_date FROM daily_sales)
ORDER BY dt;
```

### Find Numeric Gaps in Sequential IDs

```sql
-- Find missing order_ids (gaps in sequence)
SELECT
    order_id + 1 AS gap_start,
    next_order_id - 1 AS gap_end
FROM (
    SELECT
        order_id,
        LEAD(order_id) OVER (ORDER BY order_id) AS next_order_id
    FROM orders
) gaps
WHERE next_order_id > order_id + 1;
```

---

## 2. Running Total with Condition Reset

```sql
-- Running total that resets when it exceeds a threshold
WITH running AS (
    SELECT
        order_id,
        order_date,
        total_amount,
        SUM(total_amount) OVER (ORDER BY order_date) AS cumulative
    FROM orders
)
SELECT
    order_id,
    order_date,
    total_amount,
    cumulative,
    cumulative / 10000 AS batch_number  -- group every $10k
FROM running
ORDER BY order_date;
```

---

## 3. Pivoting — Rows to Columns

SQL doesn't have built-in PIVOT in PostgreSQL. Use conditional aggregation:

```sql
-- Monthly sales pivot: each month becomes a column
SELECT
    product_id,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 1 THEN total_amount END) AS jan,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 2 THEN total_amount END) AS feb,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 3 THEN total_amount END) AS mar,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 4 THEN total_amount END) AS apr,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 5 THEN total_amount END) AS may,
    SUM(CASE WHEN EXTRACT(MONTH FROM order_date) = 6 THEN total_amount END) AS jun,
    SUM(total_amount) AS annual_total
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
WHERE EXTRACT(YEAR FROM order_date) = 2024
GROUP BY product_id
ORDER BY annual_total DESC;
```

### Crosstab (PostgreSQL tablefunc extension)

```sql
-- Enable the extension first
CREATE EXTENSION IF NOT EXISTS tablefunc;

-- Use crosstab for dynamic pivoting
SELECT * FROM crosstab(
    'SELECT department_id, gender, COUNT(*)
     FROM employees GROUP BY 1, 2 ORDER BY 1, 2',
    'SELECT DISTINCT gender FROM employees ORDER BY 1'
) AS ct (department_id INT, F BIGINT, M BIGINT, O BIGINT);
```

### Unpivot — Columns to Rows

```sql
-- A wide table with one column per month → normalize to long format
SELECT
    product_id,
    'jan' AS month, jan AS revenue FROM pivot_table WHERE jan IS NOT NULL
UNION ALL
SELECT product_id, 'feb', feb FROM pivot_table WHERE feb IS NOT NULL
UNION ALL
SELECT product_id, 'mar', mar FROM pivot_table WHERE mar IS NOT NULL;
-- ... etc

-- Cleaner with VALUES in PostgreSQL:
SELECT product_id, month_name, revenue
FROM pivot_table
CROSS JOIN LATERAL (VALUES
    ('jan', jan),
    ('feb', feb),
    ('mar', mar)
) AS months(month_name, revenue)
WHERE revenue IS NOT NULL;
```

---

## 4. Top-N Per Group — Multiple Approaches

```sql
-- Method 1: ROW_NUMBER subquery (cleanest)
SELECT department_id, first_name, salary
FROM (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rn
    FROM employees
) t WHERE rn <= 3;

-- Method 2: DENSE_RANK (includes ties at boundary)
SELECT department_id, first_name, salary
FROM (
    SELECT *, DENSE_RANK() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rnk
    FROM employees
) t WHERE rnk <= 3;

-- Method 3: Lateral subquery (PostgreSQL)
SELECT d.department_id, e.first_name, e.salary
FROM departments d
CROSS JOIN LATERAL (
    SELECT first_name, salary
    FROM employees
    WHERE department_id = d.department_id
    ORDER BY salary DESC
    LIMIT 3
) e;

-- Method 4: Self-join (avoid — O(n²) for large tables)
SELECT e1.first_name, e1.salary, e1.department_id
FROM employees e1
WHERE (
    SELECT COUNT(*) FROM employees e2
    WHERE e2.department_id = e1.department_id AND e2.salary > e1.salary
) < 3;
```

---

## 5. Cumulative Distribution — Percentile Buckets

```sql
-- Assign revenue to quartile buckets across customers
WITH customer_revenue AS (
    SELECT customer_id, SUM(total_amount) AS total_spent
    FROM orders
    GROUP BY customer_id
)
SELECT
    customer_id,
    total_spent,
    NTILE(4) OVER (ORDER BY total_spent)          AS quartile,
    CASE NTILE(4) OVER (ORDER BY total_spent)
        WHEN 4 THEN 'High Value'
        WHEN 3 THEN 'Medium-High'
        WHEN 2 THEN 'Medium-Low'
        WHEN 1 THEN 'Low Value'
    END AS customer_tier
FROM customer_revenue
ORDER BY total_spent DESC;
```

---

## 6. Sessionization — Group Events into Sessions

```sql
-- Group web events into sessions (new session if > 30 min gap)
WITH event_gaps AS (
    SELECT
        user_id,
        event_time,
        LAG(event_time) OVER (PARTITION BY user_id ORDER BY event_time) AS prev_event_time,
        CASE
            WHEN event_time - LAG(event_time) OVER (PARTITION BY user_id ORDER BY event_time)
                 > INTERVAL '30 minutes'
            THEN 1 ELSE 0
        END AS is_new_session
    FROM user_events
),
sessions AS (
    SELECT
        user_id,
        event_time,
        SUM(is_new_session) OVER (PARTITION BY user_id ORDER BY event_time) AS session_id
    FROM event_gaps
)
SELECT
    user_id,
    session_id,
    MIN(event_time) AS session_start,
    MAX(event_time) AS session_end,
    COUNT(*) AS event_count,
    MAX(event_time) - MIN(event_time) AS session_duration
FROM sessions
GROUP BY user_id, session_id
ORDER BY user_id, session_start;
```

---

## 7. Date Spine — Fill Missing Periods

```sql
-- Fill missing months with 0 revenue (common analytics requirement)
WITH month_spine AS (
    SELECT generate_series(
        DATE_TRUNC('month', '2024-01-01'::DATE),
        DATE_TRUNC('month', '2024-12-01'::DATE),
        '1 month'
    )::DATE AS month
),
actual_revenue AS (
    SELECT DATE_TRUNC('month', order_date)::DATE AS month, SUM(total_amount) AS revenue
    FROM orders
    WHERE order_date BETWEEN '2024-01-01' AND '2024-12-31'
    GROUP BY 1
)
SELECT
    ms.month,
    COALESCE(ar.revenue, 0) AS revenue
FROM month_spine ms
LEFT JOIN actual_revenue ar ON ms.month = ar.month
ORDER BY ms.month;
```

---

## 8. Finding Duplicate Records

```sql
-- Find exact duplicate rows
SELECT email, COUNT(*) AS duplicates
FROM employees
GROUP BY email
HAVING COUNT(*) > 1;

-- Find full duplicate rows with row numbers (to identify which to delete)
WITH ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY email ORDER BY employee_id) AS rn
    FROM employees
)
SELECT * FROM ranked WHERE rn > 1;  -- rows to delete

-- Delete duplicates (keep lowest employee_id)
DELETE FROM employees
WHERE employee_id NOT IN (
    SELECT MIN(employee_id) FROM employees GROUP BY email
);
```

---

## Pattern Recognition Guide

| Problem Description | Pattern |
|--------------------|---------|
| "consecutive days" / "streak" | Gaps & Islands (date - rn) |
| "missing dates" / "gaps in sequence" | Date spine + LEFT JOIN or LEAD gap detection |
| "rows to columns" / "pivot" | Conditional aggregation (CASE + SUM/COUNT) |
| "top N per group" | ROW_NUMBER() in subquery |
| "events grouped into sessions" | LAG + cumulative SUM |
| "percentile / tier" | NTILE or PERCENT_RANK |
| "hierarchy / org chart" | Recursive CTE |
| "duplicates" | GROUP BY + HAVING COUNT > 1 |
| "before/after comparison" | LAG/LEAD |
| "running total" | SUM() OVER (ORDER BY ...) |

---

## Practice Problems

1. **[Hard]** Find the longest consecutive login streak per user → [solution](../../problems/hard/009_longest_streak.md)
2. **[Hard]** Pivot monthly product sales (rows → columns) → [solution](../../problems/hard/010_monthly_pivot.md)
3. **[Hard]** Sessionize web events with a 30-minute idle timeout → [solution](../../problems/hard/011_sessionization.md)
4. **[Hard]** Find and remove duplicate customer records → [solution](../../problems/hard/012_deduplicate.md)

---

## Interview Insights

- **Name the pattern first:** Saying "this is a gaps & islands problem" signals expert-level recognition
- **Derive the logic step-by-step:** Walk through with a 5-row example before writing the full query
- **Pivoting gotcha:** Dynamic pivoting (unknown number of columns) can't be done in plain SQL — requires PL/pgSQL or application-level transformation
- **Date arithmetic:** `date - ROW_NUMBER()` works because PostgreSQL allows interval arithmetic on dates when combined with integer
- **Sessionization is a Meta/Netflix/Spotify favorite** — know it cold
