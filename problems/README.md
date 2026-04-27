# Problems Bank

> Categorized SQL interview problems with full solutions, complexity analysis, and interview insights.

---

## How to Use

1. Attempt each problem before reading the solution
2. Time yourself: Easy ≤ 5 min, Medium ≤ 15 min, Hard ≤ 30 min
3. After solving, compare your approach to the provided solutions
4. Read the **Interview Insights** section — this is where real interview context lives

---

## Problem Index

### 🟢 Easy (Core Concepts)

| # | Problem | Tags | Time |
|---|---------|------|------|
| [001](./easy/001_filter_and_sort.md) | Filter and Sort Employees | `filtering` `sorting` | 3 min |
| [002](./easy/002_basic_group_by.md) | Employee Count Per Department | `aggregation` `group-by` | 5 min |

---

### 🟡 Medium (Pattern Recognition)

| # | Problem | Tags | Time |
|---|---------|------|------|
| [001](./medium/001_second_highest_salary.md) | Second Highest Salary | `window-functions` `ranking` | 10 min |
| [002](./medium/002_top_earner_per_dept.md) | Top Earner Per Department | `window-functions` `top-n` | 10 min |
| [003](./medium/003_running_total_reset.md) | Running Total with Reset | `window-functions` `cumulative` | 15 min |

---

### 🔴 Hard (Advanced Patterns)

| # | Problem | Tags | Time |
|---|---------|------|------|
| [001](./hard/001_consecutive_login_streak.md) | Longest Consecutive Login Streak | `gaps-islands` `date-arithmetic` | 25 min |
| [002](./hard/002_sessionization.md) | Sessionize Web Events | `gaps-islands` `lag` `sessionization` | 30 min |
| [003](./hard/003_cohort_retention.md) | Cohort Retention Analysis | `cohorts` `pivoting` `date-arithmetic` | 30 min |

---

## Pattern Guide

| Pattern | Problems | Learn It |
|---------|---------|---------|
| **Gaps & Islands** | Hard 001, 002 | Consecutive sequences, sessionization |
| **Top-N per Group** | Medium 002 | Dense_rank vs row_number |
| **Running Total** | Medium 003 | Window frame clause |
| **Cohort Analysis** | Hard 003 | Date arithmetic, pivoting |
| **Anti-join** | Easy 002 | LEFT JOIN ... WHERE IS NULL |

---

## Adding Your Own Problems

Follow the template structure:
1. Problem statement + schema + sample data + expected output
2. At least one correct solution with explanation
3. Time & space complexity
4. Interview insights section

See [CONTRIBUTING.md](../CONTRIBUTING.md) for the full template.
