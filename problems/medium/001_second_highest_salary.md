# Problem 001 — Second Highest Salary

**Difficulty:** Medium
**Tags:** `window-functions` `ranking` `subquery`
**Source:** LeetCode 176 / Classic

---

## Problem Statement

Find the second highest salary from the `employees` table. If no second highest salary exists, return NULL.

### Schema

```sql
CREATE TABLE employees (
    employee_id  INT PRIMARY KEY,
    first_name   VARCHAR(50),
    salary       NUMERIC(10,2)
);
```

### Sample Data

| employee_id | first_name | salary |
|-------------|------------|--------|
| 1 | Alice | 95000 |
| 2 | Bob | 72000 |
| 3 | Carol | 58000 |
| 4 | Dave | 95000 |

### Expected Output

| second_highest_salary |
|----------------------|
| 72000 |

**Edge case — only one distinct salary:**
| second_highest_salary |
|----------------------|
| NULL |

---

## Approach 1 — DENSE_RANK (Most Robust)

```sql
SELECT MAX(salary) AS second_highest_salary
FROM (
    SELECT salary, DENSE_RANK() OVER (ORDER BY salary DESC) AS rnk
    FROM employees
) ranked
WHERE rnk = 2;
```

**Why DENSE_RANK?** DENSE_RANK groups ties. If Alice and Dave both earn 95000, they both get rank 1; Bob at 72000 gets rank 2. ROW_NUMBER would split the tie and may return the wrong result.

**Time complexity:** O(n log n) — sorting for window function  
**Works in:** PostgreSQL, MySQL 8+, SQL Server 2012+

---

## Approach 2 — MAX with Exclusion (Simple, Classic)

```sql
SELECT MAX(salary) AS second_highest_salary
FROM employees
WHERE salary < (SELECT MAX(salary) FROM employees);
```

**Why this works:** Exclude the highest salary, then MAX of remaining = second highest. Returns NULL naturally if all salaries are equal (no rows remain).

**Time complexity:** O(n) — two sequential scans  
**Works in:** All SQL databases

---

## Approach 3 — LIMIT/OFFSET (Fragile with Ties)

```sql
SELECT DISTINCT salary AS second_highest_salary
FROM employees
ORDER BY salary DESC
LIMIT 1 OFFSET 1;
```

**Warning:** `DISTINCT` before sort is required — without it, tied top salaries consume OFFSET rows. Returns empty result (not NULL) when only one distinct salary exists. Wrap in a subquery for NULL:

```sql
SELECT (
    SELECT DISTINCT salary FROM employees ORDER BY salary DESC LIMIT 1 OFFSET 1
) AS second_highest_salary;
```

---

## Approach 4 — Subquery Anti-join (Classic Interview Answer)

```sql
SELECT MAX(e1.salary) AS second_highest_salary
FROM employees e1
WHERE e1.salary NOT IN (SELECT MAX(salary) FROM employees);
```

---

## Generalization — Nth Highest Salary

```sql
-- Nth highest (change 2 to N-1)
SELECT DISTINCT salary AS nth_highest
FROM employees e1
WHERE (N-1) = (
    SELECT COUNT(DISTINCT salary) FROM employees e2 WHERE e2.salary > e1.salary
);
-- N=2: returns second highest
-- N=3: returns third highest
```

---

## Interview Insights

- **Always ask about ties** — "What if two people have the same highest salary?" determines your approach
- **NULL handling** — Approach 2 returns NULL naturally; Approach 3 returns empty set (fix with outer query)
- **Follow-up:** "Now find the Nth highest salary for any N" → DENSE_RANK approach generalizes cleanly
- **This is LeetCode #176** — very common as a warm-up at FAANG and fintech companies
