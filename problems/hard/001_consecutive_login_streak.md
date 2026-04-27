# Problem 001 — Longest Consecutive Login Streak

**Difficulty:** Hard
**Tags:** `gaps-islands` `window-functions` `date-arithmetic`
**Source:** Meta / Airbnb / Spotify

---

## Problem Statement

Given a `user_logins` table, find the longest consecutive daily login streak for each user. Return user_id, the streak length, the start date, and the end date of the longest streak. If a user has multiple streaks of equal length, return the most recent one.

### Schema

```sql
CREATE TABLE user_logins (
    user_id    INT,
    login_date DATE,
    PRIMARY KEY (user_id, login_date)  -- one row per user per day
);
```

### Sample Data

| user_id | login_date |
|---------|-----------|
| 1 | 2024-01-01 |
| 1 | 2024-01-02 |
| 1 | 2024-01-03 |
| 1 | 2024-01-05 |
| 1 | 2024-01-06 |
| 2 | 2024-01-01 |
| 2 | 2024-01-03 |

### Expected Output

| user_id | max_streak | streak_start | streak_end |
|---------|-----------|-------------|-----------|
| 1 | 3 | 2024-01-01 | 2024-01-03 |
| 2 | 1 | 2024-01-03 | 2024-01-03 |

---

## Solution — Gaps & Islands Pattern

**Key insight:** For consecutive dates, `login_date - ROW_NUMBER()` is constant for all rows in the same streak (a "group date"). Rows in the same group belong to the same island.

```sql
WITH numbered AS (
    -- Step 1: Assign a sequential row number per user
    SELECT
        user_id,
        login_date,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY login_date
        ) AS rn
    FROM user_logins
),
grouped AS (
    -- Step 2: The "group date" is constant for consecutive days
    -- Example: dates 3,4,5 with rn 1,2,3 → group_date = 2,2,2 (same!)
    -- Gap: dates 3,4,6 with rn 1,2,3 → group_dates = 2,2,3 (different for 6!)
    SELECT
        user_id,
        login_date,
        login_date - (rn || ' days')::INTERVAL AS group_date
    FROM numbered
),
streaks AS (
    -- Step 3: Each (user_id, group_date) pair is one streak (island)
    SELECT
        user_id,
        group_date,
        MIN(login_date) AS streak_start,
        MAX(login_date) AS streak_end,
        COUNT(*)        AS streak_length
    FROM grouped
    GROUP BY user_id, group_date
),
ranked_streaks AS (
    -- Step 4: Rank streaks per user by length (descending), then by recency
    SELECT
        user_id,
        streak_length,
        streak_start,
        streak_end,
        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY streak_length DESC, streak_start DESC  -- longest + most recent
        ) AS rnk
    FROM streaks
)
-- Step 5: Keep only the top streak per user
SELECT
    user_id,
    streak_length AS max_streak,
    streak_start,
    streak_end
FROM ranked_streaks
WHERE rnk = 1
ORDER BY user_id;
```

**Time complexity:** O(n log n) — sorting for window functions  
**Space complexity:** O(n) for CTEs  
**Works in:** PostgreSQL, MySQL 8+, SQL Server 2012+

---

## Walkthrough with Example

User 1's data after Step 1 (numbered):

| login_date | rn | date - rn (group_date) |
|-----------|----|-----------------------|
| 2024-01-01 | 1 | 2023-12-31 |
| 2024-01-02 | 2 | 2023-12-31 |
| 2024-01-03 | 3 | 2023-12-31 |
| 2024-01-05 | 4 | 2024-01-01 |
| 2024-01-06 | 5 | 2024-01-01 |

Group `2023-12-31` → streak of 3 (Jan 1–3)  
Group `2024-01-01` → streak of 2 (Jan 5–6)

---

## Edge Cases

```sql
-- Edge 1: User logged in only once → streak of 1
-- Edge 2: All logins consecutive → one long streak
-- Edge 3: No logins → no rows in output (correct behavior)
-- Edge 4: Duplicate login_date → PRIMARY KEY prevents this; handle if no PK:

WITH deduped AS (
    SELECT DISTINCT user_id, login_date FROM user_logins
)
-- Then proceed with the same CTE chain above using 'deduped' instead of 'user_logins'
```

---

## Interview Insights

- **Name the pattern first:** "This is a gaps & islands problem. The key is that consecutive dates subtract their row numbers to give a constant group key."
- **Walk through with 3–4 rows:** Draw the table on the whiteboard showing `date - rn` before writing any code.
- **Why ROW_NUMBER not RANK?** RANK creates gaps on ties; ROW_NUMBER gives unique sequential numbers needed for the date subtraction math.
- **Follow-up:** "Find users with a current active streak of at least 7 days" → filter `streak_end = CURRENT_DATE AND streak_length >= 7`
- **Follow-up:** "Find users who logged in every day last month" → filter WHERE streak_start <= FIRST_DAY_OF_MONTH AND streak_end >= LAST_DAY_OF_MONTH
- **Common mistake:** Not deduplicating before windowing — if a user has two rows for the same date, the math breaks.
