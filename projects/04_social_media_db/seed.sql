-- =============================================================================
-- Project 04: Social Media Database — Seed Data
-- =============================================================================

INSERT INTO users (username, display_name, bio, is_verified) VALUES
    ('alice_dev',    'Alice Johnson',  'Software Engineer | Coffee lover',      TRUE),
    ('bob_codes',    'Bob Smith',      'Full-stack developer, open source fan', FALSE),
    ('carol_data',   'Carol Davis',    'Data Scientist @BigCo | Python nerd',   TRUE),
    ('dave_ml',      'Dave Wilson',    'ML Engineer, research + production',    TRUE),
    ('eve_ux',       'Eve Martinez',   'UX Designer | Making things beautiful', FALSE),
    ('frank_ops',    'Frank Lee',      'DevOps & Platform engineering',         FALSE),
    ('grace_pm',     'Grace Taylor',   'Product Manager, ex-startup founder',   FALSE),
    ('henry_sec',    'Henry Brown',    'Security researcher, bug bounty hunter',FALSE),
    ('iris_ios',     'Iris Chen',      'iOS developer, Swift & SwiftUI',        FALSE),
    ('jack_web',     'Jack Kim',       'Frontend developer, React & TypeScript',FALSE);

-- Follow relationships (simulating a social graph)
INSERT INTO follows (follower_id, following_id, followed_at) VALUES
    (1, 2, '2024-01-10'), (1, 3, '2024-01-11'), (1, 4, '2024-01-15'),
    (2, 1, '2024-01-12'), (2, 3, '2024-01-13'), (2, 5, '2024-01-20'),
    (3, 1, '2024-01-14'), (3, 4, '2024-01-16'), (3, 6, '2024-01-18'),
    (4, 1, '2024-01-16'), (4, 3, '2024-01-17'), (4, 7, '2024-01-22'),
    (5, 2, '2024-01-21'), (5, 3, '2024-01-22'), (5, 8, '2024-02-01'),
    (6, 1, '2024-01-19'), (6, 3, '2024-01-20'), (6, 4, '2024-01-25'),
    (7, 1, '2024-01-23'), (7, 4, '2024-01-24'), (7, 9, '2024-02-05'),
    (8, 5, '2024-02-02'), (8, 6, '2024-02-03'),
    (9, 7, '2024-02-06'), (9,10, '2024-02-07'),
    (10,1, '2024-02-10'), (10,9, '2024-02-11');

INSERT INTO posts (user_id, content, created_at, like_count, comment_count) VALUES
    (1, 'Just shipped a new feature using PostgreSQL window functions 🚀 The LEAD/LAG pattern is so powerful for time-series analysis.', '2024-03-01 09:00:00', 42, 8),
    (3, 'Thread: Why I switched from pandas to DuckDB for local analytics. Short version: 10x faster on 100M row datasets 🦆', '2024-03-01 10:30:00', 78, 15),
    (4, 'Hot take: Most ML models in production don''t need GPUs. Optimized CPU inference on a good API server is often better ROI.', '2024-03-02 08:00:00', 156, 32),
    (2, 'Finally understood CTEs! They''re not just syntactic sugar — the planner handles them differently from subqueries in PostgreSQL 12+.', '2024-03-02 11:00:00', 29, 6),
    (1, 'Today I learned: BRIN indexes are incredible for time-series tables. 1/1000th the size of a B-tree with similar performance for range scans.', '2024-03-03 09:30:00', 65, 12),
    (5, 'Redesigned our onboarding flow. Completion rate went from 34% to 71%. Key insight: show value BEFORE asking for sign-up.', '2024-03-03 14:00:00', 203, 28),
    (3, 'Redis sorted sets are underrated for leaderboards. O(log n) insert + range queries. Built a real-time leaderboard serving 50K/s with 3 Redis instances.', '2024-03-04 09:00:00', 91, 17),
    (4, 'Running vector similarity search at scale: HNSW vs IVF-Flat tradeoffs. HNSW wins for < 10M vectors, IVF-Flat scales better.', '2024-03-04 11:00:00', 88, 14),
    (6, 'k8s tip: Use PodDisruptionBudgets when running stateful databases on k8s. Learned this the hard way 😅', '2024-03-05 10:00:00', 37, 5),
    (2, 'PostgreSQL EXPLAIN ANALYZE tip: always check "Rows Removed by Filter" — that number tells you if you need an index.', '2024-03-05 15:00:00', 54, 9),
    (1, 'CAP theorem deep dive: the CA choice doesn''t really exist in distributed systems. It''s always CP vs AP once you acknowledge partitions happen.', '2024-03-06 09:00:00', 72, 18),
    (3, 'Python + DuckDB + dbt = the modern lightweight analytics stack. No Spark required for most analytical workloads under 1TB.', '2024-03-06 10:30:00', 110, 22),
    (10,'Just deployed my first React app to production! Used TypeScript throughout — caught so many bugs at compile time.', '2024-03-07 11:00:00', 18, 4),
    (9, 'SwiftUI tips thread 🧵 1. Use @StateObject for data that lives as long as the view. 2. Prefer LazyVStack for long lists.', '2024-03-07 14:00:00', 45, 8),
    (4, 'Database interview tip: when asked to optimize a slow query, start with EXPLAIN ANALYZE, not "add an index." The plan tells you what to do.', '2024-03-08 09:00:00', 189, 35);

INSERT INTO hashtags (tag) VALUES
    ('postgresql'), ('sql'), ('nosql'), ('redis'), ('mongodb'),
    ('machinelearning'), ('python'), ('kubernetes'), ('swiftui'), ('react'),
    ('database'), ('dataengineering'), ('backend'), ('systemdesign'), ('career');

INSERT INTO post_tags (post_id, hashtag_id) VALUES
    (1,1),(1,2),(1,11),  -- postgresql, sql, database
    (2,7),(2,12),         -- python, dataengineering
    (3,6),(3,13),         -- machinelearning, backend
    (4,1),(4,2),          -- postgresql, sql
    (5,1),(5,11),         -- postgresql, database
    (6,15),               -- career
    (7,4),(7,11),         -- redis, database
    (8,6),(8,14),         -- machinelearning, systemdesign
    (9,8),(9,13),         -- kubernetes, backend
    (10,1),(10,2),        -- postgresql, sql
    (11,11),(11,14),      -- database, systemdesign
    (12,7),(12,12),       -- python, dataengineering
    (13,10),(13,13),      -- react, backend
    (14,9),               -- swiftui
    (15,2),(15,11),(15,14),(15,15); -- sql, database, systemdesign, career

INSERT INTO likes (user_id, post_id, liked_at) VALUES
    (2,1,'2024-03-01 09:15:00'),(3,1,'2024-03-01 09:30:00'),(4,1,'2024-03-01 10:00:00'),
    (1,2,'2024-03-01 11:00:00'),(4,2,'2024-03-01 11:30:00'),(6,2,'2024-03-01 12:00:00'),
    (1,3,'2024-03-02 08:30:00'),(2,3,'2024-03-02 09:00:00'),(3,3,'2024-03-02 09:30:00'),
    (5,3,'2024-03-02 10:00:00'),(6,3,'2024-03-02 10:30:00'),
    (1,4,'2024-03-02 12:00:00'),(3,4,'2024-03-02 12:30:00'),
    (2,5,'2024-03-03 10:00:00'),(4,5,'2024-03-03 10:30:00'),(6,5,'2024-03-03 11:00:00'),
    (1,6,'2024-03-03 15:00:00'),(3,6,'2024-03-03 15:30:00'),(4,6,'2024-03-03 16:00:00'),
    (1,7,'2024-03-04 09:30:00'),(4,7,'2024-03-04 10:00:00'),
    (1,8,'2024-03-04 11:30:00'),(3,8,'2024-03-04 12:00:00'),
    (1,10,'2024-03-05 16:00:00'),(3,10,'2024-03-05 16:30:00'),
    (2,11,'2024-03-06 09:30:00'),(3,11,'2024-03-06 10:00:00'),(4,11,'2024-03-06 10:30:00'),
    (1,12,'2024-03-06 11:00:00'),(4,12,'2024-03-06 11:30:00'),
    (1,15,'2024-03-08 09:30:00'),(2,15,'2024-03-08 10:00:00'),(3,15,'2024-03-08 10:30:00'),
    (5,15,'2024-03-08 11:00:00'),(6,15,'2024-03-08 11:30:00');

INSERT INTO comments (post_id, user_id, content, created_at) VALUES
    (1, 2, 'Which specific window function pattern? LAG for time-series comparison?', '2024-03-01 09:20:00'),
    (1, 3, 'Window functions completely changed how I write analytics queries. CTEs + windows = ❤️', '2024-03-01 09:45:00'),
    (3, 1, 'Counterpoint: CPU inference only scales if your model fits in RAM. Large models still need GPUs.', '2024-03-02 08:30:00'),
    (3, 6, 'What inference framework are you using? ONNX Runtime? TorchScript?', '2024-03-02 09:15:00'),
    (4, 1, 'In PostgreSQL 12+, CTEs are NOT fences by default. The planner can inline them. Pre-12 they were optimization fences.', '2024-03-02 11:30:00'),
    (5, 4, 'How does BRIN handle non-monotonic inserts? It breaks down if rows are inserted out of order, right?', '2024-03-03 10:00:00'),
    (5, 1, 'Exactly right @dave_ml — BRIN only works for physically-ordered data. Append-only time-series tables are ideal.', '2024-03-03 10:15:00'),
    (7, 1, 'Built something similar. What''s your eviction policy? allkeys-lru?', '2024-03-04 09:30:00'),
    (7, 3, 'allkeys-lru for the leaderboard cache, volatile-lru for session data on a separate instance.', '2024-03-04 09:45:00'),
    (15,1, 'I always tell this to interviewers — "I would run EXPLAIN ANALYZE first" is the right answer.', '2024-03-08 10:00:00'),
    (15,3, 'Also: check pg_stat_statements for queries that are slow IN AGGREGATE, not just single slow queries.', '2024-03-08 10:15:00');
