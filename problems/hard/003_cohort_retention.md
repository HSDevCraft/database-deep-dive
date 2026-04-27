# Problem 003 — Cohort Retention Analysis

**Difficulty:** Hard
**Tags:** `cohorts` `window-functions` `date-arithmetic` `pivoting`
**Source:** Airbnb / DoorDash / Growth Analytics

---

## Problem Statement

Given an `orders` table, calculate the monthly cohort retention table. A user's cohort is the month of their first order. Retention for month N means the user placed an order in the Nth month after their cohort month. Return a pivoted table showing retention percentages for months 0 through 5.

### Schema

```sql
CREATE TABLE orders (
    order_id    BIGINT PRIMARY KEY,
    user_id     INT NOT NULL,
    order_date  DATE NOT NULL
);
```

### Expected Output (Pivoted Retention Table)

| cohort_month | cohort_size | m0 | m1 | m2 | m3 | m4 | m5 |
|-------------|-------------|----|----|----|----|----|----|
| 2023-10 | 120 | 100% | 42% | 35% | 31% | 28% | 25% |
| 2023-11 | 98 | 100% | 38% | 30% | 27% | — | — |
| 2023-12 | 145 | 100% | 44% | 38% | — | — | — |

(M0 = cohort month itself, always 100%. — = not enough data yet)

---

## Solution — Step by Step

```sql
-- Step 1: Find each user's first order month (their cohort)
WITH user_cohorts AS (
    SELECT
        user_id,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM orders
    GROUP BY user_id
),

-- Step 2: For each order, calculate how many months after cohort it occurred
user_activity AS (
    SELECT
        o.user_id,
        uc.cohort_month,
        DATE_TRUNC('month', o.order_date)::DATE AS order_month,
        -- Number of months between cohort month and this order month
        (EXTRACT(YEAR  FROM DATE_TRUNC('month', o.order_date)) -
         EXTRACT(YEAR  FROM uc.cohort_month)) * 12 +
        (EXTRACT(MONTH FROM DATE_TRUNC('month', o.order_date)) -
         EXTRACT(MONTH FROM uc.cohort_month))        AS months_after
    FROM orders o
    JOIN user_cohorts uc ON o.user_id = uc.user_id
),

-- Step 3: Count distinct retained users per (cohort_month, months_after)
retention_counts AS (
    SELECT
        cohort_month,
        months_after,
        COUNT(DISTINCT user_id) AS retained_users
    FROM user_activity
    WHERE months_after BETWEEN 0 AND 5
    GROUP BY cohort_month, months_after
),

-- Step 4: Get cohort sizes (number of users in each cohort)
cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size FROM user_cohorts GROUP BY 1
)

-- Step 5: Pivot into columns M0–M5 with retention percentages
SELECT
    TO_CHAR(rc.cohort_month, 'YYYY-MM')                     AS cohort_month,
    cs.cohort_size,
    ROUND(100.0 * MAX(CASE WHEN months_after = 0 THEN retained_users END) / cs.cohort_size) || '%' AS m0,
    ROUND(100.0 * MAX(CASE WHEN months_after = 1 THEN retained_users END) / cs.cohort_size) || '%' AS m1,
    ROUND(100.0 * MAX(CASE WHEN months_after = 2 THEN retained_users END) / cs.cohort_size) || '%' AS m2,
    ROUND(100.0 * MAX(CASE WHEN months_after = 3 THEN retained_users END) / cs.cohort_size) || '%' AS m3,
    ROUND(100.0 * MAX(CASE WHEN months_after = 4 THEN retained_users END) / cs.cohort_size) || '%' AS m4,
    ROUND(100.0 * MAX(CASE WHEN months_after = 5 THEN retained_users END) / cs.cohort_size) || '%' AS m5
FROM retention_counts rc
JOIN cohort_sizes cs ON rc.cohort_month = cs.cohort_month
GROUP BY rc.cohort_month, cs.cohort_size
ORDER BY rc.cohort_month;
```

---

## Alternative: Long Format (Easier to Query Programmatically)

```sql
SELECT
    TO_CHAR(rc.cohort_month, 'YYYY-MM') AS cohort_month,
    cs.cohort_size,
    rc.months_after,
    rc.retained_users,
    ROUND(100.0 * rc.retained_users / cs.cohort_size, 1) AS retention_pct
FROM retention_counts rc       -- from CTEs above
JOIN cohort_sizes cs ON rc.cohort_month = cs.cohort_month
ORDER BY cohort_month, months_after;
```

---

## Edge Cases

```sql
-- Edge 1: User orders multiple times in same month → COUNT DISTINCT handles it
-- Edge 2: Future months have no data → CASE WHEN returns NULL (shows as blank)
-- Edge 3: Very new cohort → M0=100%, all others NULL (expected)
-- Edge 4: User in multiple cohorts? → Impossible; cohort = first order month
```

---

## Interview Insights

- **Name the building blocks:** "This is a cohort retention analysis. I'll need: (1) cohort assignment, (2) activity join, (3) months_after calculation, (4) aggregation, (5) optional pivot."
- **The months_after formula** using `(year_diff * 12) + month_diff` is robust across year boundaries — `DATE_PART('month', age(...))` alone breaks if years differ
- **Long vs pivoted format:** Most interviewers are happy with long format; only pivot if explicitly asked — it adds complexity without analytical value
- **Follow-up:** "How would you calculate week-over-week retention?" → Same approach, use `EXTRACT(WEEK FROM ...)` instead of month truncation
- **M0 is always 100%** by definition — if it's not, you have a bug in cohort assignment
- **This is a very common analytics engineering interview question** at growth-stage companies
