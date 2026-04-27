-- =============================================================================
-- Project 03: Analytics Dashboard — Schema
-- Database: PostgreSQL 16
-- =============================================================================

CREATE TABLE IF NOT EXISTS accounts (
    account_id    SERIAL PRIMARY KEY,
    name          VARCHAR(200) NOT NULL,
    plan          VARCHAR(30) DEFAULT 'free' CHECK (plan IN ('free','starter','pro','enterprise')),
    created_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS users (
    user_id       SERIAL PRIMARY KEY,
    account_id    INT NOT NULL REFERENCES accounts(account_id),
    email         VARCHAR(200) UNIQUE NOT NULL,
    signed_up_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    last_seen_at  TIMESTAMP,
    country       VARCHAR(10)
);

CREATE TABLE IF NOT EXISTS events (
    event_id      BIGSERIAL PRIMARY KEY,
    user_id       INT NOT NULL REFERENCES users(user_id),
    account_id    INT NOT NULL REFERENCES accounts(account_id),
    event_type    VARCHAR(100) NOT NULL,  -- 'page_view', 'click', 'signup', 'upgrade', etc.
    session_id    VARCHAR(100),
    occurred_at   TIMESTAMP NOT NULL DEFAULT NOW(),
    properties    JSONB DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS funnel_definitions (
    funnel_id     SERIAL PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    steps         JSONB NOT NULL  -- [{"step":1,"event":"signup"},{"step":2,"event":"upgrade"}]
);

-- Indexes for time-series query patterns
CREATE INDEX idx_events_user_time    ON events(user_id, occurred_at DESC);
CREATE INDEX idx_events_account_time ON events(account_id, occurred_at DESC);
CREATE INDEX idx_events_type_time    ON events(event_type, occurred_at DESC);
CREATE INDEX idx_events_occurred     ON events(occurred_at DESC);
CREATE INDEX idx_events_properties   ON events USING GIN(properties);
CREATE INDEX idx_users_signup        ON users(signed_up_at);
CREATE INDEX idx_users_account       ON users(account_id);

-- Materialized view: daily event counts by type (refresh nightly)
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_daily_event_counts AS
SELECT
    DATE_TRUNC('day', occurred_at)::DATE  AS event_date,
    account_id,
    event_type,
    COUNT(*)                              AS event_count,
    COUNT(DISTINCT user_id)               AS unique_users,
    COUNT(DISTINCT session_id)            AS unique_sessions
FROM events
GROUP BY 1, 2, 3;

CREATE UNIQUE INDEX ON mv_daily_event_counts(event_date, account_id, event_type);

-- Materialized view: daily active users per account
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_dau AS
SELECT
    DATE_TRUNC('day', occurred_at)::DATE  AS event_date,
    account_id,
    COUNT(DISTINCT user_id)               AS dau
FROM events
GROUP BY 1, 2;

CREATE UNIQUE INDEX ON mv_dau(event_date, account_id);
