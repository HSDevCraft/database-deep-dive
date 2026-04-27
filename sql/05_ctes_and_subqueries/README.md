# Module 05 — CTEs and Subqueries

> Write readable, modular SQL. CTEs are how senior engineers structure complex queries.

---

## Learning Objectives

- Write scalar, correlated, and table subqueries correctly
- Refactor deeply nested subqueries into readable CTEs
- Write recursive CTEs for hierarchical data (org charts, categories)
- Know when subqueries outperform CTEs and vice versa

---

## 🎯 Interviewer Lens

CTEs and subqueries test **query decomposition skills** — the ability to break a complex problem into logical steps. Interviewers watch for:

1. Can you avoid deeply nested, unreadable subqueries?
2. Do you know when a correlated subquery is a performance trap?
3. Can you traverse hierarchical data with a recursive CTE?
4. Do you know the difference between `IN`, `EXISTS`, and `JOIN` for filtering?

---

## 1. Subqueries

### Scalar Subquery — Returns a Single Value

```sql
-- Employees earning above the company average
SELECT first_name, salary
FROM employees
WHERE salary > (SELECT AVG(salary) FROM employees);

-- In SELECT clause — shows company avg alongside each row
SELECT
    first_name,
    salary,
    (SELECT ROUND(AVG(salary), 2) FROM employees) AS company_avg,
    salary - (SELECT AVG(salary) FROM employees)  AS diff_from_avg
FROM employees
ORDER BY diff_from_avg DESC;
```

### Correlated Subquery — References Outer Query

Executes once *per row* of the outer query — can be slow on large tables.

```sql
-- Employees earning more than the average of their own department
SELECT first_name, salary, department_id
FROM employees e1
WHERE salary > (
    SELECT AVG(salary)
    FROM employees e2
    WHERE e2.department_id = e1.department_id   -- correlation
)
ORDER BY department_id, salary DESC;

-- Find the most recent order per customer (correlated)
SELECT customer_id, order_id, order_date, total_amount
FROM orders o1
WHERE order_date = (
    SELECT MAX(order_date)
    FROM orders o2
    WHERE o2.customer_id = o1.customer_id
);
```

**Performance note:** Rewrite correlated subqueries with window functions or JOINs when tables are large.

### Table Subquery — Returns a Table

```sql
-- Use a subquery as a derived table
SELECT dept_stats.department_id, dept_stats.avg_salary
FROM (
    SELECT department_id, ROUND(AVG(salary), 2) AS avg_salary
    FROM employees
    GROUP BY department_id
) AS dept_stats
WHERE dept_stats.avg_salary > 70000;
```

---

## 2. IN vs EXISTS vs JOIN

All three can filter rows — but they differ in performance and semantics.

```sql
-- Find customers who have placed at least one order

-- Method 1: IN (simple, readable, slow with large subquery result)
SELECT customer_name
FROM customers
WHERE customer_id IN (SELECT DISTINCT customer_id FROM orders);

-- Method 2: EXISTS (stops at first match, efficient for large tables)
SELECT customer_name
FROM customers c
WHERE EXISTS (
    SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id
);

-- Method 3: INNER JOIN (fastest when index exists, may duplicate rows)
SELECT DISTINCT c.customer_name
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id;

-- Find customers who have NOT placed an order

-- NOT IN (DANGEROUS with NULLs: if any customer_id is NULL, returns 0 rows!)
SELECT customer_name
FROM customers
WHERE customer_id NOT IN (SELECT customer_id FROM orders WHERE customer_id IS NOT NULL);

-- NOT EXISTS (safe with NULLs, preferred)
SELECT customer_name
FROM customers c
WHERE NOT EXISTS (
    SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id
);

-- LEFT JOIN anti-join (also safe)
SELECT c.customer_name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;
```

**Critical interview point:** `NOT IN` with a subquery returns ZERO rows if the subquery returns ANY NULL. This is the most dangerous SQL trap.

---

## 3. CTEs — Common Table Expressions

```sql
-- Basic CTE: rewrite the subquery above
WITH dept_averages AS (
    SELECT
        department_id,
        ROUND(AVG(salary), 2) AS avg_salary
    FROM employees
    GROUP BY department_id
)
SELECT e.first_name, e.salary, da.avg_salary
FROM employees e
JOIN dept_averages da ON e.department_id = da.department_id
WHERE e.salary > da.avg_salary
ORDER BY e.department_id, e.salary DESC;
```

### Multiple CTEs (Chain)

```sql
-- Step 1: monthly revenue
-- Step 2: rank months
-- Step 3: show top 3 months
WITH monthly_revenue AS (
    SELECT
        TO_CHAR(order_date, 'YYYY-MM') AS month,
        SUM(total_amount) AS revenue
    FROM orders
    GROUP BY TO_CHAR(order_date, 'YYYY-MM')
),
ranked_months AS (
    SELECT
        month,
        revenue,
        RANK() OVER (ORDER BY revenue DESC) AS rnk
    FROM monthly_revenue
)
SELECT month, revenue
FROM ranked_months
WHERE rnk <= 3;
```

### CTE to Avoid Repeating Window Functions

```sql
WITH employee_ranks AS (
    SELECT
        employee_id,
        first_name,
        department_id,
        salary,
        ROW_NUMBER() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rn,
        AVG(salary) OVER (PARTITION BY department_id) AS dept_avg
    FROM employees
)
SELECT first_name, department_id, salary, dept_avg
FROM employee_ranks
WHERE rn = 1;  -- highest earner per department
```

---

## 4. Recursive CTEs — Hierarchical Data

Recursive CTEs are used for:
- Org charts (employee → manager → director → VP → CEO)
- Category trees (category → subcategory → sub-subcategory)
- Graph traversal (connected components)
- Date series generation

```sql
-- Recursive CTE structure:
WITH RECURSIVE cte_name AS (
    -- Anchor: base case (starting rows)
    SELECT ... FROM table WHERE condition

    UNION ALL

    -- Recursive: join CTE back to table
    SELECT ... FROM table JOIN cte_name ON ...
)
SELECT * FROM cte_name;
```

### Example 1: Org Chart Traversal

```sql
-- Traverse the entire management hierarchy from CEO down
WITH RECURSIVE org_chart AS (
    -- Anchor: top-level managers (no manager)
    SELECT
        employee_id,
        first_name,
        manager_id,
        0 AS depth,
        first_name::TEXT AS path
    FROM employees
    WHERE manager_id IS NULL

    UNION ALL

    -- Recursive: add direct reports
    SELECT
        e.employee_id,
        e.first_name,
        e.manager_id,
        oc.depth + 1,
        oc.path || ' → ' || e.first_name
    FROM employees e
    JOIN org_chart oc ON e.manager_id = oc.employee_id
)
SELECT
    REPEAT('  ', depth) || first_name AS indented_name,
    depth,
    path
FROM org_chart
ORDER BY path;
```

### Example 2: Generate a Date Series

```sql
-- Generate every day in January 2024
WITH RECURSIVE date_series AS (
    SELECT DATE '2024-01-01' AS dt

    UNION ALL

    SELECT dt + INTERVAL '1 day'
    FROM date_series
    WHERE dt < DATE '2024-01-31'
)
SELECT dt FROM date_series;

-- PostgreSQL shortcut (no recursion needed):
SELECT generate_series('2024-01-01'::DATE, '2024-01-31'::DATE, '1 day')::DATE AS dt;
```

### Example 3: Category Tree Depth

```sql
-- Find the full path for each category
WITH RECURSIVE category_path AS (
    -- Root categories
    SELECT category_id, category_name, parent_id, category_name::TEXT AS full_path
    FROM categories
    WHERE parent_id IS NULL

    UNION ALL

    SELECT c.category_id, c.category_name, c.parent_id,
           cp.full_path || ' > ' || c.category_name
    FROM categories c
    JOIN category_path cp ON c.parent_id = cp.category_id
)
SELECT * FROM category_path ORDER BY full_path;
```

---

## 5. CTE vs Subquery — When to Use Which

| Situation | Use |
|-----------|-----|
| One-time use, simple | Subquery |
| Reused multiple times in query | CTE |
| Complex multi-step logic | CTE (chained) |
| Hierarchical / graph data | Recursive CTE |
| PostgreSQL materialization needed | CTE with `MATERIALIZED` hint |
| Performance critical, inline | Subquery (CTEs may be materialized) |

**PostgreSQL note:** As of PostgreSQL 12, CTEs are inlined by default (like subqueries). Pre-12, they were always materialized (acted as optimization fences). Use `WITH cte AS MATERIALIZED (...)` or `WITH cte AS NOT MATERIALIZED (...)` to control.

---

## Practice Problems

1. **[Medium]** List products whose price is above the average price of their category → [solution](../../problems/medium/009_correlated_subquery_category.md)
2. **[Medium]** Find the top 2 selling products per category using CTEs → [solution](../../problems/medium/010_cte_top_n_category.md)
3. **[Hard]** Traverse an org chart recursively to find all subordinates of a given manager → [solution](../../problems/hard/005_recursive_org_chart.md)
4. **[Hard]** NOT IN trap: why does this query return 0 rows? Fix it → [solution](../../problems/hard/006_not_in_null_trap.md)

---

## Interview Insights

- **Readable > clever:** Interviewers want to see CTEs that *explain the steps*, not one-liner subqueries they have to mentally parse
- **Recursive CTE structure:** Must have anchor + `UNION ALL` + recursive term. `UNION` (not ALL) would deduplicate, which changes semantics for graphs
- **NOT IN null trap** is one of the top "tricky SQL" questions — always mention this when using NOT IN
- **EXISTS is better than IN** for large subquery results because EXISTS short-circuits at the first match
- **Depth limit:** Most databases have a max recursion depth (PostgreSQL default: 100). Always add a depth counter and WHERE depth < N as a safety guard
