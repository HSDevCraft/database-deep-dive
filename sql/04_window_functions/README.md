# Module 04 — Window Functions

> The most powerful and most tested advanced SQL feature. Window functions separate junior from senior candidates.

---

## Learning Objectives

- Write window functions with any OVER clause configuration
- Solve ranking, running total, moving average, and lag/lead problems
- Understand PARTITION BY vs GROUP BY
- Know which function to use for which problem type

---

## 🎯 Interviewer Lens

Window functions are tested at **every mid-to-senior SQL interview**. They:
1. Replace complex self-joins with clean, readable code
2. Solve "top N per group" — one of the most common interview problems
3. Enable period-over-period comparison with LAG/LEAD
4. Compute running totals without subqueries

**The key insight interviewers want:** Window functions compute across rows *related to the current row* without collapsing the result set (unlike GROUP BY).

---

## Syntax Blueprint

```sql
function_name(expression)
OVER (
    [PARTITION BY col1, col2, ...]  -- groups/windows (optional)
    [ORDER BY col3 ASC/DESC]        -- row ordering within window (optional)
    [frame_clause]                  -- which rows to include (optional)
)
```

**PARTITION BY** = like GROUP BY, but keeps all rows  
**ORDER BY** = determines row order within each partition  
**Frame clause** = ROWS/RANGE BETWEEN ... (for running totals, moving averages)

---

## 1. Ranking Functions

### ROW_NUMBER — Unique sequential rank (no ties)

```sql
-- Rank employees by salary within each department
SELECT
    department_id,
    first_name,
    salary,
    ROW_NUMBER() OVER (
        PARTITION BY department_id
        ORDER BY salary DESC
    ) AS rank_in_dept
FROM employees;
```

### RANK — Ties get the same rank, gaps after ties

```sql
-- Rank with gaps: two employees at rank 1 → next is rank 3
SELECT
    department_id,
    first_name,
    salary,
    RANK() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rank_in_dept
FROM employees;
```

### DENSE_RANK — Ties get the same rank, NO gaps

```sql
-- No gaps: two employees at rank 1 → next is rank 2
SELECT
    department_id,
    first_name,
    salary,
    DENSE_RANK() OVER (PARTITION BY department_id ORDER BY salary DESC) AS dense_rank
FROM employees;
```

### NTILE — Divide rows into N buckets

```sql
-- Assign employees to salary quartiles (4 buckets)
SELECT
    first_name,
    salary,
    NTILE(4) OVER (ORDER BY salary ASC) AS quartile
FROM employees;
```

---

## 2. Top-N Per Group — The Most-Asked Pattern

```sql
-- Top 3 earners per department (the classic)
SELECT department_id, first_name, salary, rn
FROM (
    SELECT
        department_id,
        first_name,
        salary,
        ROW_NUMBER() OVER (
            PARTITION BY department_id
            ORDER BY salary DESC
        ) AS rn
    FROM employees
) ranked
WHERE rn <= 3;

-- Use DENSE_RANK if you want ties included at every level:
-- If 3 people tie for 2nd, DENSE_RANK gets all 3; ROW_NUMBER picks just one
SELECT department_id, first_name, salary, rnk
FROM (
    SELECT
        department_id,
        first_name,
        salary,
        DENSE_RANK() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rnk
    FROM employees
) ranked
WHERE rnk <= 3;
```

### Second Highest Salary

```sql
-- The classic interview question
SELECT DISTINCT salary
FROM (
    SELECT salary, DENSE_RANK() OVER (ORDER BY salary DESC) AS rnk FROM employees
) r
WHERE rnk = 2;

-- Handle case where no second salary exists (return NULL)
SELECT MAX(salary) AS second_highest
FROM employees
WHERE salary < (SELECT MAX(salary) FROM employees);
```

---

## 3. LAG and LEAD — Accessing Adjacent Rows

```sql
-- Compare each month's revenue to previous month
SELECT
    TO_CHAR(order_date, 'YYYY-MM')  AS month,
    SUM(total_amount)               AS revenue,
    LAG(SUM(total_amount), 1, 0)    OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM'))
                                    AS prev_revenue,
    SUM(total_amount) - LAG(SUM(total_amount), 1, 0)
                                    OVER (ORDER BY TO_CHAR(order_date, 'YYYY-MM'))
                                    AS revenue_delta
FROM orders
GROUP BY TO_CHAR(order_date, 'YYYY-MM')
ORDER BY month;
```

```sql
-- Find the next event for each user
SELECT
    user_id,
    event_type,
    event_time,
    LEAD(event_type) OVER (PARTITION BY user_id ORDER BY event_time) AS next_event,
    LEAD(event_time) OVER (PARTITION BY user_id ORDER BY event_time) AS next_event_time
FROM user_events;
```

**LAG(col, n, default):** n rows back, default if no row exists  
**LEAD(col, n, default):** n rows forward, default if no row exists

---

## 4. Running Totals and Moving Averages

### Running Total

```sql
SELECT
    order_date,
    total_amount,
    SUM(total_amount) OVER (ORDER BY order_date) AS running_total,
    SUM(total_amount) OVER (
        PARTITION BY EXTRACT(YEAR FROM order_date)
        ORDER BY order_date
    ) AS ytd_revenue     -- running total reset per year
FROM orders
ORDER BY order_date;
```

### Moving Average (7-day rolling window)

```sql
SELECT
    sale_date,
    daily_revenue,
    ROUND(AVG(daily_revenue) OVER (
        ORDER BY sale_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW  -- 7-day window
    ), 2) AS moving_avg_7d
FROM daily_sales
ORDER BY sale_date;
```

### Frame Clause Reference

```sql
-- Common frame patterns:
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW  -- cumulative (running total)
ROWS BETWEEN 6 PRECEDING AND CURRENT ROW          -- 7-row rolling window
ROWS BETWEEN 3 PRECEDING AND 3 FOLLOWING           -- centered 7-row window
ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING   -- reverse cumulative
ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING -- whole partition
```

---

## 5. Aggregate Functions as Window Functions

Any aggregate can be used as a window function:

```sql
-- Each employee's salary vs department average
SELECT
    first_name,
    department_id,
    salary,
    ROUND(AVG(salary) OVER (PARTITION BY department_id), 2)  AS dept_avg,
    salary - AVG(salary) OVER (PARTITION BY department_id)   AS diff_from_avg,
    MAX(salary) OVER (PARTITION BY department_id)            AS dept_max,
    ROUND(
        100.0 * salary / SUM(salary) OVER (PARTITION BY department_id), 1
    )                                                        AS pct_of_dept_payroll
FROM employees
ORDER BY department_id, salary DESC;
```

---

## 6. FIRST_VALUE and LAST_VALUE

```sql
-- Compare each employee's salary to the highest earner in their dept
SELECT
    first_name,
    department_id,
    salary,
    FIRST_VALUE(salary) OVER (
        PARTITION BY department_id
        ORDER BY salary DESC
    ) AS dept_max_salary,
    LAST_VALUE(salary) OVER (
        PARTITION BY department_id
        ORDER BY salary DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING  -- IMPORTANT!
    ) AS dept_min_salary  -- LAST_VALUE needs explicit frame, default is odd
FROM employees
ORDER BY department_id, salary DESC;
```

**LAST_VALUE gotcha:** The default frame is `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`, so LAST_VALUE often returns the current row. Always specify the full frame explicitly.

---

## 7. Percentile Functions

```sql
-- Median salary overall and per department
SELECT
    department_id,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY salary) AS median_salary,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY salary) AS p25,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY salary) AS p75
FROM employees
GROUP BY department_id;

-- Window version: each employee's percentile rank
SELECT
    first_name,
    salary,
    PERCENT_RANK() OVER (ORDER BY salary) AS pct_rank,   -- 0 to 1
    CUME_DIST()    OVER (ORDER BY salary) AS cume_dist   -- fraction of rows <= this
FROM employees;
```

---

## Pattern Cheat Sheet

| Problem | Function |
|---------|----------|
| Unique sequential number | `ROW_NUMBER()` |
| Rank with gaps on ties | `RANK()` |
| Rank without gaps | `DENSE_RANK()` |
| Assign to N buckets | `NTILE(N)` |
| Top N per group | `ROW_NUMBER()` in subquery + WHERE rn <= N |
| Previous row value | `LAG(col)` |
| Next row value | `LEAD(col)` |
| Running total | `SUM() OVER (ORDER BY ...)` |
| 7-day rolling avg | `AVG() OVER (... ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)` |
| % of group total | `col / SUM(col) OVER (PARTITION BY ...)` |
| Median | `PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY col)` |

---

## Practice Problems

1. **[Medium]** Find the top earner in each department → [solution](../../problems/medium/006_top_earner_per_dept.md)
2. **[Medium]** Find the second highest salary in the company → [solution](../../problems/medium/007_second_highest_salary.md)
3. **[Medium]** Show each month's revenue with the previous month and % change → [solution](../../problems/medium/008_mom_revenue_change.md)
4. **[Hard]** For each product, show 3-month rolling average revenue → [solution](../../problems/hard/003_rolling_avg_revenue.md)
5. **[Hard]** Find all employees in each department earning above the 75th percentile → [solution](../../problems/hard/004_above_75th_percentile.md)

---

## Interview Insights

- **ROW_NUMBER vs DENSE_RANK:** The interviewer often specifies "what happens with ties?" — that's your cue to ask and choose accordingly
- **Subquery required:** Window functions cannot be used directly in WHERE. Always wrap in a subquery or CTE
- **No PARTITION BY** = the whole result set is one partition
- **No ORDER BY in OVER** = no defined ordering (dangerous for LAG/LEAD, fine for non-ordered aggregates like SUM)
- **LAST_VALUE frame bug** is a classic gotcha — senior interviewers specifically test this
- **PostgreSQL FILTER** clause (`COUNT(*) FILTER (WHERE ...)`) is a clean alternative to CASE inside aggregates
