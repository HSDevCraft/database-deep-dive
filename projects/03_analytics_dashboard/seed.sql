-- =============================================================================
-- Project 03: Analytics Dashboard — Seed Data
-- =============================================================================

INSERT INTO accounts (name, plan) VALUES
    ('Acme Corp',     'pro'),
    ('Beta Startup',  'starter'),
    ('Gamma LLC',     'enterprise'),
    ('Delta Free',    'free');

INSERT INTO users (account_id, email, signed_up_at, last_seen_at, country) VALUES
    (1, 'alice@acme.com',   '2024-01-05 09:00:00', '2024-03-15 18:00:00', 'US'),
    (1, 'bob@acme.com',     '2024-01-10 10:30:00', '2024-03-14 12:00:00', 'US'),
    (1, 'carol@acme.com',   '2024-01-20 08:00:00', '2024-03-10 09:00:00', 'CA'),
    (2, 'dave@beta.com',    '2024-02-01 14:00:00', '2024-03-15 11:00:00', 'UK'),
    (2, 'eve@beta.com',     '2024-02-10 11:00:00', '2024-03-12 14:00:00', 'UK'),
    (3, 'frank@gamma.com',  '2024-01-15 09:30:00', '2024-03-15 17:00:00', 'DE'),
    (3, 'grace@gamma.com',  '2024-01-18 13:00:00', '2024-03-15 16:00:00', 'DE'),
    (3, 'henry@gamma.com',  '2024-02-05 10:00:00', '2024-03-13 10:00:00', 'FR'),
    (4, 'iris@delta.com',   '2024-03-01 09:00:00', '2024-03-10 09:00:00', 'US'),
    (4, 'jack@delta.com',   '2024-03-05 11:00:00', '2024-03-15 11:00:00', 'US');

-- Events spanning 75 days (Jan–Mar 2024) for trend analysis
INSERT INTO events (user_id, account_id, event_type, session_id, occurred_at, properties) VALUES
    -- User 1 (Alice) — active user with varied events
    (1,1,'page_view',  'S001','2024-01-05 09:05:00', '{"page":"/dashboard"}'),
    (1,1,'click',      'S001','2024-01-05 09:08:00', '{"element":"export_btn"}'),
    (1,1,'page_view',  'S002','2024-01-12 10:00:00', '{"page":"/reports"}'),
    (1,1,'report_view','S002','2024-01-12 10:02:00', '{"report_type":"weekly"}'),
    (1,1,'page_view',  'S003','2024-01-19 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'upgrade',    'S003','2024-01-19 09:15:00', '{"plan_from":"starter","plan_to":"pro"}'),
    (1,1,'page_view',  'S004','2024-01-26 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'report_view','S004','2024-01-26 09:10:00', '{"report_type":"monthly"}'),
    (1,1,'page_view',  'S005','2024-02-02 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'click',      'S005','2024-02-02 09:05:00', '{"element":"share_btn"}'),
    (1,1,'page_view',  'S006','2024-02-09 09:00:00', '{"page":"/settings"}'),
    (1,1,'page_view',  'S007','2024-02-16 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'report_view','S007','2024-02-16 09:05:00', '{"report_type":"weekly"}'),
    (1,1,'page_view',  'S008','2024-02-23 09:00:00', '{"page":"/reports"}'),
    (1,1,'page_view',  'S009','2024-03-01 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'click',      'S009','2024-03-01 09:10:00', '{"element":"export_btn"}'),
    (1,1,'page_view',  'S010','2024-03-08 09:00:00', '{"page":"/dashboard"}'),
    (1,1,'report_view','S010','2024-03-08 09:05:00', '{"report_type":"monthly"}'),
    (1,1,'page_view',  'S011','2024-03-15 09:00:00', '{"page":"/dashboard"}'),
    -- User 2 (Bob)
    (2,1,'page_view',  'S020','2024-01-10 10:35:00', '{"page":"/dashboard"}'),
    (2,1,'click',      'S020','2024-01-10 10:40:00', '{"element":"help_btn"}'),
    (2,1,'page_view',  'S021','2024-01-24 11:00:00', '{"page":"/reports"}'),
    (2,1,'report_view','S021','2024-01-24 11:05:00', '{"report_type":"weekly"}'),
    (2,1,'page_view',  'S022','2024-02-07 09:00:00', '{"page":"/dashboard"}'),
    (2,1,'page_view',  'S023','2024-02-21 10:00:00', '{"page":"/dashboard"}'),
    (2,1,'upgrade',    'S023','2024-02-21 10:15:00', '{"plan_from":"free","plan_to":"starter"}'),
    (2,1,'page_view',  'S024','2024-03-06 09:00:00', '{"page":"/dashboard"}'),
    (2,1,'page_view',  'S025','2024-03-14 12:05:00', '{"page":"/reports"}'),
    -- User 4 (Dave) — Beta account
    (4,2,'page_view',  'S040','2024-02-01 14:05:00', '{"page":"/onboarding"}'),
    (4,2,'click',      'S040','2024-02-01 14:10:00', '{"element":"next_step"}'),
    (4,2,'page_view',  'S041','2024-02-08 10:00:00', '{"page":"/dashboard"}'),
    (4,2,'report_view','S041','2024-02-08 10:05:00', '{"report_type":"weekly"}'),
    (4,2,'page_view',  'S042','2024-02-15 09:00:00', '{"page":"/dashboard"}'),
    (4,2,'upgrade',    'S042','2024-02-15 09:20:00', '{"plan_from":"free","plan_to":"starter"}'),
    (4,2,'page_view',  'S043','2024-02-22 10:00:00', '{"page":"/settings"}'),
    (4,2,'page_view',  'S044','2024-03-01 09:00:00', '{"page":"/dashboard"}'),
    (4,2,'page_view',  'S045','2024-03-15 11:05:00', '{"page":"/reports"}'),
    -- Users 6-8 (Gamma — Enterprise)
    (6,3,'page_view',  'S060','2024-01-15 09:35:00', '{"page":"/dashboard"}'),
    (6,3,'report_view','S060','2024-01-15 09:40:00', '{"report_type":"custom"}'),
    (6,3,'click',      'S060','2024-01-15 09:45:00', '{"element":"api_key"}'),
    (6,3,'page_view',  'S061','2024-01-22 10:00:00', '{"page":"/dashboard"}'),
    (6,3,'page_view',  'S062','2024-01-29 09:00:00', '{"page":"/analytics"}'),
    (7,3,'page_view',  'S070','2024-01-18 13:05:00', '{"page":"/dashboard"}'),
    (7,3,'report_view','S070','2024-01-18 13:10:00', '{"report_type":"monthly"}'),
    (7,3,'page_view',  'S071','2024-02-01 09:00:00', '{"page":"/dashboard"}'),
    (7,3,'upgrade',    'S071','2024-02-01 09:30:00', '{"plan_from":"pro","plan_to":"enterprise"}'),
    (8,3,'page_view',  'S080','2024-02-05 10:05:00', '{"page":"/onboarding"}'),
    (8,3,'click',      'S080','2024-02-05 10:10:00', '{"element":"invite_team"}'),
    (8,3,'page_view',  'S081','2024-02-12 10:00:00', '{"page":"/dashboard"}'),
    (8,3,'page_view',  'S082','2024-03-13 10:05:00', '{"page":"/reports"}');

-- Refresh materialized views
REFRESH MATERIALIZED VIEW mv_daily_event_counts;
REFRESH MATERIALIZED VIEW mv_dau;
