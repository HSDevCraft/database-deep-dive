# Problem 002 — Top Earner Per Department

**Difficulty:** Medium
**Tags:** `window-functions` `ranking` `top-n`
**Source:** Classic / Meta / Amazon

---

## Problem Statement

Find the highest-earning employee in each department. If there is a tie, return all tied employees. Return department name, employee name, and salary.

### Schema

```sql
CREATE TABLE employees (employee_id INT, first_name VARCHAR(50), salary NUMERIC(10,2), department_id INT);
CREATE TABLE departments (department_id INT PRIMARY KEY, department_name VARCHAR(100));
```

### Sample Data

**employees:**
| employee_id | first_name | salary | department_id |
|-------------|------------|--------|---------------|
| 1 | Alice | 95000 | 1 |
| 2 | Bob | 72000 | 1 |
| 3 | Carol | 95000 | 1 |
| 4 | Dave | 88000 | 2 |
| 5 | Eve | 82000 | 2 |

**departments:**
| department_id | department_name |
|---------------|----------------|
| 1 | Engineering |
| 2 | Marketing |

### Expected Output

| department_name | employee_name | salary |
|----------------|--------------|--------|
| Engineering | Alice | 95000 |
| Engineering | Carol | 95000 |
| Marketing | Dave | 88000 |

---

## Approach 1 — DENSE_RANK (Recommended for Ties)

```sql
SELECT
    d.department_name,
    e.first_name AS employee_name,
    e.salary
FROM (
    SELECT
        employee_id,
        first_name,
        salary,
        department_id,
        DENSE_RANK() OVER (PARTITION BY department_id ORDER BY salary DESC) AS rnk
    FROM employees
) e
JOIN departments d ON e.department_id = d.department_id
WHERE e.rnk = 1
ORDER BY d.department_name, e.salary DESC;
```

**Why DENSE_RANK not ROW_NUMBER?**  
ROW_NUMBER would arbitrarily pick one of Alice/Carol (both 95k). DENSE_RANK assigns both rank 1, so both appear.

---

## Approach 2 — Correlated Subquery (Classic, slower at scale)

```sql
SELECT
    d.department_name,
    e.first_name AS employee_name,
    e.salary
FROM employees e
JOIN departments d ON e.department_id = d.department_id
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department_id = e.department_id   -- correlation
)
ORDER BY d.department_name;
```

**Performance:** O(n²) — one subquery per row. Works but slow on large tables. The window function approach is better.

---

## Approach 3 — JOIN on MAX (Alternative)

```sql
SELECT d.department_name, e.first_name, e.salary
FROM employees e
JOIN departments d ON e.department_id = d.department_id
JOIN (
    SELECT department_id, MAX(salary) AS max_salary
    FROM employees
    GROUP BY department_id
) dept_max ON e.department_id = dept_max.department_id
          AND e.salary = dept_max.max_salary
ORDER BY d.department_name;
```

---

## Interview Insights

- **"What about ties?"** is the critical follow-up. ROW_NUMBER picks one arbitrarily; DENSE_RANK includes all. Always ask the interviewer.
- **ROW_NUMBER + rn=1** = exactly one result per department (good when you want a single winner, e.g., "the most senior employee hired first")
- **DENSE_RANK + rnk=1** = all tied winners (good when "all top earners" is the requirement)
- **Approach comparison:** Window function (Approach 1) > GROUP BY + JOIN (Approach 3) > Correlated subquery (Approach 2) for performance
- **Follow-up:** "Now return top 3 per department" → just change `WHERE rnk = 1` to `WHERE rnk <= 3`
