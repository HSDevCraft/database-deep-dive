-- =============================================================================
-- Project 03: Analytics Dashboard — Business Queries
-- =============================================================================

-- 1. DAU / WAU / MAU (Daily, Weekly, Monthly Active Users) per account
SELECT
    account_id,
    COUNT(DISTINCT CASE WHEN occurred_at >= CURRENT_DATE - 1   THEN user_id END) AS dau,
    COUNT(DISTINCT CASE WHEN occurred_at >= CURRENT_DATE - 7   THEN user_id END) AS wau,
    COUNT(DISTINCT CASE WHEN occurred_at >= CURRENT_DATE - 30  THEN user_id END) AS mau,
    ROUND(
        COUNT(DISTINCT CASE WHEN occurred_at >= CURRENT_DATE - 1 THEN user_id END)::NUMERIC /
        NULLIF(COUNT(DISTINCT CASE WHEN occurred_at >= CURRENT_DATE - 30 THEN user_id END), 0)
    , 2) AS stickiness_ratio  -- DAU/MAU: 0.2+ is good, 0.5+ is great
FROM events
GROUP BY account_id;

-- 2. DAU trend over last 30 days (gap-filled so 0-day rows appear)
WITH date_spine AS (
    SELECT generate_series(
        CURRENT_DATE - INTERVAL '29 days',
        CURRENT_DATE,
        '1 day'
    )::DATE AS event_date
),
daily_active AS (
    SELECT DATE_TRUNC('day', occurred_at)::DATE AS event_date,
           COUNT(DISTINCT user_id)              AS dau
    FROM events
    GROUP BY 1
)
SELECT
    ds.event_date,
    COALESCE(da.dau, 0) AS dau
FROM date_spine ds
LEFT JOIN daily_active da ON ds.event_date = da.event_date
ORDER BY ds.event_date;

-- 3. User retention: % of users from each signup cohort active on day N
WITH user_cohorts AS (
    SELECT user_id,
           DATE_TRUNC('day', signed_up_at)::DATE AS signup_date
    FROM users
),
user_activity AS (
    SELECT DISTINCT user_id,
           DATE_TRUNC('day', occurred_at)::DATE AS active_date
    FROM events
),
retention AS (
    SELECT
        uc.signup_date,
        (ua.active_date - uc.signup_date)   AS day_number,
        COUNT(DISTINCT uc.user_id)          AS retained_users
    FROM user_cohorts uc
    JOIN user_activity ua ON uc.user_id = ua.user_id
    GROUP BY 1, 2
),
cohort_sizes AS (
    SELECT signup_date, COUNT(*) AS cohort_size FROM user_cohorts GROUP BY 1
)
SELECT
    r.signup_date,
    cs.cohort_size,
    r.day_number,
    r.retained_users,
    ROUND(100.0 * r.retained_users / cs.cohort_size, 1) AS retention_pct
FROM retention r
JOIN cohort_sizes cs ON r.signup_date = cs.signup_date
WHERE r.day_number IN (0, 1, 7, 14, 30)
ORDER BY r.signup_date, r.day_number;

-- 4. Funnel analysis: signup → first_report → upgrade conversion
WITH funnel_events AS (
    SELECT
        user_id,
        MAX(CASE WHEN event_type = 'page_view' THEN occurred_at END)   AS first_page_view,
        MAX(CASE WHEN event_type = 'report_view' THEN occurred_at END) AS first_report,
        MAX(CASE WHEN event_type = 'upgrade' THEN occurred_at END)     AS first_upgrade
    FROM events
    GROUP BY user_id
)
SELECT
    COUNT(*)                                                     AS total_users,
    COUNT(first_page_view)                                       AS step1_page_view,
    COUNT(first_report)                                          AS step2_report_view,
    COUNT(first_upgrade)                                         AS step3_upgrade,
    ROUND(100.0 * COUNT(first_report)  / NULLIF(COUNT(first_page_view), 0), 1) AS s1_to_s2_pct,
    ROUND(100.0 * COUNT(first_upgrade) / NULLIF(COUNT(first_report),    0), 1) AS s2_to_s3_pct,
    ROUND(100.0 * COUNT(first_upgrade) / NULLIF(COUNT(first_page_view), 0), 1) AS overall_pct
FROM funnel_events;

-- 5. Feature adoption: most used event types
SELECT
    event_type,
    COUNT(*)                                           AS total_events,
    COUNT(DISTINCT user_id)                            AS unique_users,
    ROUND(100.0 * COUNT(DISTINCT user_id) /
          (SELECT COUNT(DISTINCT user_id) FROM events), 1) AS user_adoption_pct
FROM events
GROUP BY event_type
ORDER BY unique_users DESC;

-- 6. Power users: users in top 10% by event count (last 30 days)
WITH user_activity AS (
    SELECT user_id, COUNT(*) AS event_count
    FROM events
    WHERE occurred_at >= NOW() - INTERVAL '30 days'
    GROUP BY user_id
)
SELECT
    u.email,
    ua.event_count,
    PERCENT_RANK() OVER (ORDER BY ua.event_count) AS percentile
FROM user_activity ua
JOIN users u ON ua.user_id = u.user_id
WHERE PERCENT_RANK() OVER (ORDER BY ua.event_count) >= 0.90
ORDER BY ua.event_count DESC;

-- 7. Account health score: composite metric
SELECT
    a.name                                                      AS account,
    a.plan,
    COUNT(DISTINCT u.user_id)                                   AS total_users,
    COUNT(DISTINCT CASE WHEN e.occurred_at >= NOW() - INTERVAL '7 days'
                        THEN e.user_id END)                     AS wau,
    ROUND(
        COUNT(DISTINCT CASE WHEN e.occurred_at >= NOW() - INTERVAL '7 days'
                            THEN e.user_id END)::NUMERIC
        / NULLIF(COUNT(DISTINCT u.user_id), 0) * 100, 0
    )                                                           AS weekly_active_pct,
    MAX(e.occurred_at)::DATE                                    AS last_activity
FROM accounts a
LEFT JOIN users u  ON a.account_id = u.account_id
LEFT JOIN events e ON a.account_id = e.account_id
GROUP BY a.account_id, a.name, a.plan
ORDER BY weekly_active_pct DESC;

-- 8. Event volume by hour of day (usage patterns)
SELECT
    EXTRACT(HOUR FROM occurred_at)::INT AS hour_of_day,
    COUNT(*)                             AS total_events,
    ROUND(AVG(COUNT(*)) OVER (), 1)     AS avg_per_hour
FROM events
GROUP BY 1
ORDER BY 1;

-- 9. Users who churned: active in Jan, not seen since Feb
WITH jan_users AS (
    SELECT DISTINCT user_id FROM events
    WHERE occurred_at BETWEEN '2024-01-01' AND '2024-01-31'
),
feb_onwards AS (
    SELECT DISTINCT user_id FROM events
    WHERE occurred_at >= '2024-02-01'
)
SELECT u.user_id, u.email, u.signed_up_at, u.last_seen_at
FROM jan_users j
LEFT JOIN feb_onwards f ON j.user_id = f.user_id
JOIN users u ON j.user_id = u.user_id
WHERE f.user_id IS NULL
ORDER BY u.last_seen_at;
