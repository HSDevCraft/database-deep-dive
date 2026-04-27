# Problem 001 — Filter and Sort Employees

**Difficulty:** Easy
**Tags:** `filtering` `sorting` `basics`
**Source:** Original

---

## Problem Statement

Given the `employees` table, find all employees who were hired after January 1, 2021. Return their full name (concatenated), hire date, and salary, sorted by hire date descending, then salary descending.

### Schema

```sql
CREATE TABLE employees (
    employee_id  SERIAL PRIMARY KEY,
    first_name   VARCHAR(50),
    last_name    VARCHAR(50),
    hire_date    DATE,
    salary       NUMERIC(10,2),
    department_id INT
);
```

### Sample Data

| employee_id | first_name | last_name | hire_date | salary |
|-------------|------------|-----------|-----------|--------|
| 1 | Alice | Johnson | 2019-03-15 | 95000 |
| 2 | Bob | Smith | 2020-07-01 | 72000 |
| 3 | Carol | Davis | 2021-01-10 | 58000 |
| 4 | Dave | Wilson | 2022-05-20 | 68000 |
| 5 | Eve | Martinez | 2023-09-01 | 62000 |

### Expected Output

| full_name | hire_date | salary |
|-----------|-----------|--------|
| Eve Martinez | 2023-09-01 | 62000 |
| Dave Wilson | 2022-05-20 | 68000 |
| Carol Davis | 2021-01-10 | 58000 |

---

## Solution

```sql
SELECT
    first_name || ' ' || last_name AS full_name,
    hire_date,
    salary
FROM employees
WHERE hire_date > '2021-01-01'
ORDER BY hire_date DESC, salary DESC;
```

**Complexity:** O(n log n) for sort  
**Works in:** PostgreSQL, MySQL 8+, SQL Server, SQLite

---

## Interview Insights

- **Common mistake:** Using `>=` instead of `>` with `'2021-01-01'` — the question says *after* Jan 1, not *on or after*. Confirm the exact boundary with the interviewer.
- **NULL handling:** If `hire_date` could be NULL, rows with NULL dates would be excluded by `> '2021-01-01'` (NULL comparisons are always UNKNOWN). Ask the interviewer if NULLs are possible.
- **Multi-column sort:** `ORDER BY hire_date DESC, salary DESC` — the secondary sort is a tiebreaker; confirm this is the intended behavior.
- **String concatenation:** PostgreSQL uses `||`; MySQL uses `CONCAT(first_name, ' ', last_name)`.
