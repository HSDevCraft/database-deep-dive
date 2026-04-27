# Module 02 — Joins

> The highest-frequency topic in SQL interviews. Every company tests joins. Deeply understand each type.

---

## Learning Objectives

- Write every join type correctly from memory
- Know exactly which rows survive each join
- Solve the classic join interview problems (employee-manager, customers without orders, etc.)
- Spot and fix common join mistakes (Cartesian products, wrong join key, NULL key joins)

---

## 🎯 Interviewer Lens

**Why joins dominate interviews:**  
Almost every real business question requires combining data from multiple tables. Interviewers use joins to test:
1. Do you understand *set theory* behind SQL?
2. Can you choose the right join without trial-and-error?
3. Do you know what happens with NULL join keys?
4. Can you self-join for hierarchical/recursive data?

**The 3 traps interviewers set:**
- Using INNER JOIN when the question says "all customers, even those with no orders" (needs LEFT JOIN)
- Forgetting that NULLs never match in joins — `NULL = NULL` is FALSE in a join predicate
- Creating a Cartesian product by missing a join condition

---

## Join Types — Visual Reference

```
Table A:  [1] [2] [3]          Table B:  [2] [3] [4]

INNER JOIN:         [2] [3]              (intersection)
LEFT JOIN:      [1] [2] [3]              (all of A, matched B)
RIGHT JOIN:         [2] [3] [4]          (matched A, all of B)
FULL OUTER JOIN:[1] [2] [3] [4]          (union of both)
CROSS JOIN:     every A row × every B row
```

---

## 1. INNER JOIN — Only Matching Rows

```sql
-- Employees with their department names (excludes employees with no dept)
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    d.department_name
FROM employees e
INNER JOIN departments d ON e.department_id = d.department_id;

-- Multi-table INNER JOIN
SELECT
    o.order_id,
    c.customer_name,
    p.product_name,
    oi.quantity,
    oi.unit_price
FROM orders o
INNER JOIN customers c  ON o.customer_id   = c.customer_id
INNER JOIN order_items oi ON o.order_id    = oi.order_id
INNER JOIN products p   ON oi.product_id   = p.product_id
WHERE o.order_date >= '2024-01-01'
ORDER BY o.order_date DESC;
```

**Key point:** `JOIN` without a qualifier defaults to `INNER JOIN`.

---

## 2. LEFT JOIN — All Left Rows, Matching Right

```sql
-- All customers, even those who have never placed an order
SELECT
    c.customer_id,
    c.customer_name,
    COUNT(o.order_id) AS order_count   -- 0 for customers with no orders
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.customer_name
ORDER BY order_count DESC;

-- CRITICAL interview pattern: find LEFT-only rows (anti-join)
-- "Customers who have NEVER placed an order"
SELECT
    c.customer_id,
    c.customer_name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.customer_id IS NULL;   -- <-- filter to only unmatched rows
```

**Interview trap:** The WHERE clause must filter on a column from the RIGHT table that is NULL when there's no match. Using `WHERE o.order_date IS NULL` works; `WHERE o.customer_id IS NULL` is clearer.

---

## 3. RIGHT JOIN — All Right Rows, Matching Left

```sql
-- All departments, even those with no employees assigned
SELECT
    d.department_name,
    COUNT(e.employee_id) AS headcount
FROM employees e
RIGHT JOIN departments d ON e.department_id = d.department_id
GROUP BY d.department_id, d.department_name;
```

**Professional tip:** Most engineers prefer to rewrite RIGHT JOINs as LEFT JOINs (swap table order) for readability. Both are equivalent:
```sql
-- These are identical:
FROM a RIGHT JOIN b ON ...
FROM b LEFT JOIN a ON ...  -- preferred style
```

---

## 4. FULL OUTER JOIN — All Rows from Both Tables

```sql
-- All employees and all departments, matched where possible
SELECT
    e.first_name,
    e.last_name,
    d.department_name
FROM employees e
FULL OUTER JOIN departments d ON e.department_id = d.department_id;
-- NULLs appear for employees without depts AND depts without employees
```

> **MySQL Note:** MySQL does not natively support FULL OUTER JOIN. Simulate it:
```sql
-- MySQL workaround
SELECT e.first_name, d.department_name
FROM employees e LEFT JOIN departments d ON e.department_id = d.department_id
UNION
SELECT e.first_name, d.department_name
FROM employees e RIGHT JOIN departments d ON e.department_id = d.department_id;
```

---

## 5. SELF JOIN — A Table Joined to Itself

The most visually tricky join. Used for:
- Employee → Manager hierarchy
- Finding pairs (users who follow each other)
- Comparing rows within the same table

```sql
-- Employee with their manager's name
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name  AS employee,
    m.first_name || ' ' || m.last_name  AS manager
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
-- LEFT JOIN to include employees who have no manager (top of hierarchy)

-- Find employees earning more than their manager
SELECT
    e.first_name AS employee,
    e.salary     AS emp_salary,
    m.first_name AS manager,
    m.salary     AS mgr_salary
FROM employees e
JOIN employees m ON e.manager_id = m.employee_id
WHERE e.salary > m.salary;
```

---

## 6. CROSS JOIN — Cartesian Product

Every row from A paired with every row from B. Rarely wanted but sometimes useful:

```sql
-- Generate a "size × color" product matrix
SELECT
    s.size_name,
    c.color_name
FROM sizes s
CROSS JOIN colors c;

-- Generate a 12-month calendar for every department
SELECT
    d.department_name,
    m.month_number
FROM departments d
CROSS JOIN (SELECT generate_series(1, 12) AS month_number) m;
```

**Warning:** Accidental CROSS JOINs (missing ON clause in older comma-syntax) are a common source of 10M+ row result sets. Always verify row counts after writes.

---

## 7. Non-Equi Joins — Joining on a Range

```sql
-- Assign salary grade to each employee
SELECT
    e.first_name,
    e.salary,
    sg.grade_name
FROM employees e
JOIN salary_grades sg ON e.salary BETWEEN sg.min_salary AND sg.max_salary;

-- Find all pairs of employees where one earns 2x more than the other
SELECT
    e1.first_name AS emp1,
    e2.first_name AS emp2,
    e1.salary AS sal1,
    e2.salary AS sal2
FROM employees e1
JOIN employees e2 ON e2.salary >= e1.salary * 2
                 AND e1.employee_id <> e2.employee_id;
```

---

## 8. USING Clause — Clean Syntax for Same-Name Keys

```sql
-- USING instead of ON when column names match exactly
SELECT e.first_name, d.department_name
FROM employees e
JOIN departments d USING (department_id);  -- cleaner than ON e.dept_id = d.dept_id

-- Column appears only once in SELECT * (unlike ON which duplicates it)
SELECT * FROM employees JOIN departments USING (department_id);
```

---

## Classic Interview Problems

### "Customers who have never ordered"
```sql
SELECT c.customer_id, c.customer_name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;

-- Alternatively with NOT EXISTS (often faster at scale):
SELECT customer_id, customer_name
FROM customers c
WHERE NOT EXISTS (
    SELECT 1 FROM orders o WHERE o.customer_id = c.customer_id
);
```

### "Second manager in a hierarchy" (multi-level self-join)
```sql
-- Employee, their manager, their manager's manager (grandmanager)
SELECT
    e.first_name  AS employee,
    m.first_name  AS manager,
    gm.first_name AS grand_manager
FROM employees e
LEFT JOIN employees m  ON e.manager_id  = m.employee_id
LEFT JOIN employees gm ON m.manager_id  = gm.employee_id;
```

### "Products never sold"
```sql
SELECT p.product_id, p.product_name
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
WHERE oi.product_id IS NULL;
```

---

## Join Performance Tips

| Situation | Recommendation |
|-----------|----------------|
| Join column not indexed | Add index on the FK column |
| Large table × large table | Ensure index on BOTH sides |
| High-cardinality join | Hash join (planner chooses automatically) |
| Low-cardinality join | Nested loop (planner chooses) |
| Verify plan | `EXPLAIN ANALYZE SELECT ...` |

```sql
-- Always check the join column is indexed
CREATE INDEX idx_employees_department_id ON employees(department_id);
CREATE INDEX idx_orders_customer_id ON orders(customer_id);
```

---

## Practice Problems

1. **[Easy]** List all employees with their department name. Include employees with no department → [solution](../../problems/easy/004_left_join_employees.md)
2. **[Medium]** Find customers who placed orders in 2023 but NOT in 2024 → [solution](../../problems/medium/002_join_set_difference.md)
3. **[Medium]** Display each employee with their manager's name. Show "No Manager" for top-level employees → [solution](../../problems/medium/003_self_join_hierarchy.md)
4. **[Hard]** Find pairs of employees in the same department who were hired within 30 days of each other → [solution](../../problems/hard/001_self_join_date_range.md)

---

## Interview Insights

- **Always clarify intent first:** "Should I include customers with zero orders?" — that signals LEFT vs INNER
- **NULL on the right side is your filter:** `WHERE right_table.pk IS NULL` = anti-join
- **Draw Venn diagrams mentally** — if stuck, sketch which rows survive
- **Multiple join conditions:** `ON a.id = b.id AND a.year = b.year` — multi-column joins are common with composite keys
- **Interviewers love:** employee-manager self-join, customers-with-no-orders anti-join, products-never-sold
