# Problem 002 — Sessionize Web Events

**Difficulty:** Hard
**Tags:** `gaps-islands` `window-functions` `lag` `date-arithmetic`
**Source:** Airbnb / Netflix / Analytics Engineering

---

## Problem Statement

Given a `page_events` table of user web events, group events into sessions. A new session starts when the gap between two consecutive events from the same user exceeds 30 minutes. For each session, return the user_id, session number (within that user), session start time, session end time, total number of events, and session duration in minutes.

### Schema

```sql
CREATE TABLE page_events (
    event_id   BIGINT PRIMARY KEY,
    user_id    INT NOT NULL,
    page       VARCHAR(100),
    event_time TIMESTAMP NOT NULL
);
```

### Sample Data

| event_id | user_id | page | event_time |
|----------|---------|------|-----------|
| 1 | 101 | /home | 2024-01-15 10:00:00 |
| 2 | 101 | /products | 2024-01-15 10:05:00 |
| 3 | 101 | /cart | 2024-01-15 10:12:00 |
| 4 | 101 | /home | 2024-01-15 11:00:00 |
| 5 | 101 | /checkout | 2024-01-15 11:10:00 |
| 6 | 102 | /home | 2024-01-15 09:00:00 |
| 7 | 102 | /blog | 2024-01-15 09:45:00 |

### Expected Output

| user_id | session_num | session_start | session_end | event_count | duration_minutes |
|---------|------------|--------------|------------|-------------|-----------------|
| 101 | 1 | 2024-01-15 10:00:00 | 2024-01-15 10:12:00 | 3 | 12 |
| 101 | 2 | 2024-01-15 11:00:00 | 2024-01-15 11:10:00 | 2 | 10 |
| 102 | 1 | 2024-01-15 09:00:00 | 2024-01-15 09:45:00 | 2 | 45 |

---

## Solution

```sql
WITH event_gaps AS (
    -- Step 1: Calculate time gap from the previous event per user
    SELECT
        event_id,
        user_id,
        page,
        event_time,
        LAG(event_time) OVER (
            PARTITION BY user_id
            ORDER BY event_time
        ) AS prev_event_time,
        -- Flag: 1 if this event starts a new session (gap > 30 min), else 0
        CASE
            WHEN event_time - LAG(event_time) OVER (
                PARTITION BY user_id ORDER BY event_time
            ) > INTERVAL '30 minutes'
            OR LAG(event_time) OVER (PARTITION BY user_id ORDER BY event_time) IS NULL
            THEN 1 ELSE 0
        END AS is_session_start
    FROM page_events
),
session_ids AS (
    -- Step 2: Cumulative sum of session start flags = session ID per user
    SELECT
        event_id,
        user_id,
        page,
        event_time,
        SUM(is_session_start) OVER (
            PARTITION BY user_id
            ORDER BY event_time
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS session_id
    FROM event_gaps
),
session_summary AS (
    -- Step 3: Aggregate each session
    SELECT
        user_id,
        session_id,
        MIN(event_time)                                               AS session_start,
        MAX(event_time)                                               AS session_end,
        COUNT(*)                                                      AS event_count,
        EXTRACT(EPOCH FROM MAX(event_time) - MIN(event_time)) / 60   AS duration_minutes
    FROM session_ids
    GROUP BY user_id, session_id
)
-- Step 4: Add session number per user
SELECT
    user_id,
    ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY session_start) AS session_num,
    session_start,
    session_end,
    event_count,
    ROUND(duration_minutes::NUMERIC, 1) AS duration_minutes
FROM session_summary
ORDER BY user_id, session_num;
```

---

## Logic Walkthrough

**The key insight:** Use cumulative SUM of "is this a new session?" flag.

User 101's events:

| event_time | gap | is_session_start | cumsum (session_id) |
|-----------|-----|-----------------|---------------------|
| 10:00 | NULL | 1 (first ever) | 1 |
| 10:05 | 5 min | 0 | 1 |
| 10:12 | 7 min | 0 | 1 |
| 11:00 | 48 min → > 30 | 1 | 2 |
| 11:10 | 10 min | 0 | 2 |

Session 1: events 1–3. Session 2: events 4–5. ✓

---

## Edge Cases

```sql
-- Edge 1: User has only one event → session of 1 event, duration = 0 min
-- Edge 2: All events within 30 minutes → one session
-- Edge 3: Events exactly 30 minutes apart → NOT a new session (gap must EXCEED 30 min)
-- Edge 4: Change threshold to 60 minutes → just change INTERVAL '30 minutes'
```

---

## Interview Insights

- **Name it:** "This is a sessionization problem — a variant of gaps & islands where the gap threshold is time-based rather than sequence-based."
- **The cumulative SUM trick** converts the binary flags into monotonically increasing session IDs. This is the core technique.
- **LAG IS NULL check** — the very first event per user has no previous event; it's always a session start.
- **Follow-up:** "Find the average session duration per user" → simple AVG on the session_summary CTE
- **Follow-up:** "Find users with > 5 sessions per day" → GROUP BY user_id, DATE(session_start), HAVING COUNT(*) > 5
- **Follow-up:** "Find the most common landing page per session" → add `FIRST_VALUE(page) OVER (PARTITION BY user_id, session_id ORDER BY event_time)` before aggregating
- **Meta/Netflix/Spotify** use this exact pattern for user engagement metrics — know it cold
