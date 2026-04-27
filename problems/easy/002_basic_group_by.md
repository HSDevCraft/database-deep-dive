# Problem 002 — Employee Count Per Department

**Difficulty:** Easy
**Tags:** `aggregation` `group-by` `basics`
**Source:** Original

---

## Problem Statement

Count the number of employees in each department. Include departments with zero employees. Return department name, employee count, and average salary (rounded to 2 decimal places), ordered by employee count descending.

### Schema

```sql
CREATE TABLE departments (department_id SERIAL PRIMARY KEY, department_name VARCHAR(100));
CREATE TABLE employees (employee_id SERIAL PRIMARY KEY, first_name VARCHAR(50), salary NUMERIC(10,2), department_id INT REFERENCES departments(department_id));
```

### Expected Output

| department_name | employee_count | avg_salary |
|----------------|---------------|-----------|
| Engineering | 4 | 73250.00 |
| Sales | 3 | 63333.33 |
| Finance | 2 | 107500.00 |
| HR | 2 | 66500.00 |
| Marketing | 2 | 75000.00 |

---

## Solution

```sql
SELECT
    d.department_name,
    COUNT(e.employee_id)       AS employee_count,
    ROUND(AVG(e.salary), 2)    AS avg_salary
FROM departments d
LEFT JOIN employees e ON d.department_id = e.department_id
GROUP BY d.department_id, d.department_name
ORDER BY employee_count DESC;
```

**Complexity:** O(n) scan + sort  
**Works in:** PostgreSQL, MySQL 8+, SQL Server

---

## Interview Insights

- **LEFT JOIN from departments:** Start the join from `departments` so departments with zero employees still appear (COUNT = 0, AVG = NULL). If you start from `employees` and use INNER JOIN, empty departments disappear.
- **COUNT(e.employee_id) vs COUNT(*):** Use `COUNT(e.employee_id)` — if no employees exist for a department, `e.employee_id` is NULL and COUNT(NULL) = 0. COUNT(*) would return 1 (it counts the one NULL row from the LEFT JOIN).
- **GROUP BY both columns:** `GROUP BY d.department_id, d.department_name` — always GROUP BY the primary key to avoid ambiguity. Some databases require all non-aggregated SELECT columns in GROUP BY.
- **Follow-up:** "How would you show only departments where avg salary > overall company avg?" → Add `HAVING AVG(e.salary) > (SELECT AVG(salary) FROM employees)`.
