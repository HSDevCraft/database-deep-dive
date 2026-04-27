# 🤝 Contributing to Database Interview Prep

Thank you for contributing! This guide explains how to add problems, fix errors, improve explanations, or add new content.

---

## Types of Contributions

- **Bug fixes** — incorrect SQL, wrong expected output, schema errors
- **New problems** — categorized SQL or NoSQL problems with solutions
- **Improvements** — better explanations, additional approaches, optimization notes
- **New content** — additional modules, topics, or project ideas

---

## Contribution Workflow

```bash
# 1. Fork the repository on GitHub
# 2. Clone your fork
git clone https://github.com/YOUR_USERNAME/database-interview-prep.git
cd database-interview-prep

# 3. Create a feature branch (descriptive name)
git checkout -b add/window-function-problem-ranking
# or
git checkout -b fix/incorrect-join-expected-output
# or
git checkout -b improve/cte-explanation

# 4. Make your changes following the standards below

# 5. Test your SQL (run it against a real database)

# 6. Commit with a clear message
git add .
git commit -m "feat(problems): add medium window function ranking problem"

# 7. Push and open a Pull Request
git push origin add/window-function-problem-ranking
```

---

## Commit Message Convention

Follow the pattern: `type(scope): short description`

| Type | When to use |
|------|-------------|
| `feat` | New problem, module, or project |
| `fix` | Correcting SQL, schema, or documentation errors |
| `improve` | Better explanation, added approach, optimization note |
| `docs` | README updates, cheatsheet additions |
| `refactor` | Restructuring files without changing content |

**Examples:**
```
feat(problems/medium): add top-N per group window function problem
fix(sql/02_joins): correct SELF JOIN expected output
improve(notes): add deadlock prevention strategies to transactions doc
docs(cheatsheets): add ROLLUP and CUBE to SQL cheatsheet
```

---

## Adding a New Problem

1. Identify the correct folder: `problems/easy/`, `problems/medium/`, or `problems/hard/`
2. Create a new file: `NNN_descriptive_name.md` (e.g., `015_second_highest_salary.md`)
3. Use this template:

```markdown
# Problem NNN — [Problem Title]

**Difficulty:** Easy | Medium | Hard
**Tags:** `tag1` `tag2` `tag3`
**Source:** LeetCode / HackerRank / Original / Company

---

## Problem Statement

[Clear description of what needs to be solved. Include table schema.]

### Schema

```sql
CREATE TABLE table_name (
    column_name DATA_TYPE,
    ...
);
```

### Sample Data

| col1 | col2 | col3 |
|------|------|------|
| val1 | val2 | val3 |

### Expected Output

| col1 | col2 |
|------|------|
| ...  | ...  |

---

## Approach 1 — [Method Name]

[Explain the thinking process, not just the code]

```sql
-- Your SQL solution
SELECT ...
```

**Time complexity:** O(n log n) — explain why
**Space complexity:** O(n)
**Works in:** PostgreSQL, MySQL 8+, SQL Server

---

## Approach 2 — [Alternative Method] *(optional)*

[When/why you'd use this alternative]

```sql
-- Alternative solution
```

---

## Interview Insights

- **Common mistake:** [What people often get wrong]
- **Follow-up question:** [What the interviewer typically asks next]
- **Optimization:** [If there's a faster approach at scale]
- **Edge case:** [NULL handling, empty tables, ties, etc.]
```

---

## SQL Quality Standards

All SQL must follow these standards:

```sql
-- Good: clear aliases, uppercase keywords, consistent formatting
SELECT
    e.employee_id,
    e.name,
    d.department_name,
    COUNT(p.project_id) AS project_count
FROM employees e
JOIN departments d ON e.department_id = d.department_id
LEFT JOIN projects p ON e.employee_id = p.lead_employee_id
WHERE e.hire_date >= '2020-01-01'
GROUP BY e.employee_id, e.name, d.department_name
HAVING COUNT(p.project_id) > 0
ORDER BY project_count DESC;
```

Rules:
- SQL keywords UPPERCASE
- One clause per line for queries > 3 lines
- Meaningful aliases (not `a`, `b`, `c`)
- Comment complex logic inline
- Always test against sample data before submitting

---

## Pull Request Checklist

Before opening a PR, verify:

- [ ] SQL is tested against a real database and produces the expected output
- [ ] Problem file follows the template format
- [ ] Difficulty and tags are correctly assigned
- [ ] At least one "Interview Insights" point is included
- [ ] No personal data or proprietary content included
- [ ] Commit messages follow the convention above

---

## Questions or Issues?

Open a GitHub Issue with the label `question` or `bug`. Provide:
- Which file/module has the issue
- What you expected vs what you observed
- Your database version (PostgreSQL 16, MySQL 8.3, etc.)
