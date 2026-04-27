-- =============================================================================
-- Project 04: Social Media Database — Business Queries
-- =============================================================================

-- 1. Mutual followers (users who follow each other — bidirectional)
SELECT
    u1.username AS user_a,
    u2.username AS user_b
FROM follows f1
JOIN follows f2 ON f1.follower_id   = f2.following_id
               AND f1.following_id  = f2.follower_id
JOIN users u1 ON f1.follower_id  = u1.user_id
JOIN users u2 ON f1.following_id = u2.user_id
WHERE f1.follower_id < f1.following_id  -- avoid duplicate pairs (A,B) and (B,A)
ORDER BY u1.username;

-- 2. Friends of friends: users I don't follow yet, ordered by mutual count
SELECT
    u.username             AS suggested_user,
    COUNT(*)               AS mutual_connections
FROM follows f1                                   -- people I follow
JOIN follows f2 ON f1.following_id = f2.follower_id  -- people they follow
JOIN users u    ON f2.following_id = u.user_id
WHERE f1.follower_id = 1                          -- for user_id = 1 (Alice)
  AND f2.following_id <> 1                        -- not me
  AND NOT EXISTS (                                -- not already following
      SELECT 1 FROM follows
      WHERE follower_id = 1 AND following_id = f2.following_id
  )
GROUP BY u.user_id, u.username
ORDER BY mutual_connections DESC
LIMIT 10;

-- 3. Home feed: posts from followed users, ranked by score (recency + engagement)
SELECT
    p.post_id,
    u.username,
    LEFT(p.content, 80)    AS content_preview,
    p.like_count,
    p.comment_count,
    p.created_at,
    -- Score: higher likes + comments + newer = higher rank
    ROUND(
        (p.like_count * 1.0 + p.comment_count * 2.0) /
        NULLIF(EXTRACT(EPOCH FROM NOW() - p.created_at) / 3600 + 1, 0)
    , 4)                   AS feed_score
FROM posts p
JOIN users u ON p.user_id = u.user_id
WHERE p.user_id IN (
    SELECT following_id FROM follows WHERE follower_id = 1  -- Alice's feed
)
AND p.is_deleted = FALSE
AND p.created_at >= NOW() - INTERVAL '7 days'
ORDER BY feed_score DESC
LIMIT 20;

-- 4. Influencers: top users by follower count with engagement rate
SELECT
    u.username,
    u.is_verified,
    COUNT(DISTINCT f.follower_id)                                    AS followers,
    COALESCE(SUM(p.like_count + p.comment_count), 0)                 AS total_engagement,
    COALESCE(
        ROUND(SUM(p.like_count + p.comment_count)::NUMERIC /
              NULLIF(COUNT(DISTINCT f.follower_id), 0), 2), 0
    )                                                                 AS eng_per_follower
FROM users u
LEFT JOIN follows f ON u.user_id = f.following_id
LEFT JOIN posts  p ON u.user_id = p.user_id AND p.is_deleted = FALSE
GROUP BY u.user_id, u.username, u.is_verified
ORDER BY followers DESC
LIMIT 10;

-- 5. Trending hashtags (last 7 days)
SELECT
    h.tag,
    COUNT(pt.post_id)                                                 AS post_count,
    SUM(p.like_count)                                                 AS total_likes
FROM post_tags pt
JOIN hashtags h ON pt.hashtag_id = h.hashtag_id
JOIN posts p    ON pt.post_id    = p.post_id
WHERE p.created_at >= NOW() - INTERVAL '7 days'
  AND p.is_deleted = FALSE
GROUP BY h.hashtag_id, h.tag
ORDER BY post_count DESC, total_likes DESC
LIMIT 10;

-- 6. Follow-back rate per user (% of followers they follow back)
SELECT
    u.username,
    COUNT(f_in.follower_id)                                           AS followers,
    COUNT(f_out.following_id)                                         AS following,
    COUNT(f_back.follower_id)                                         AS mutual_follows,
    ROUND(
        100.0 * COUNT(f_back.follower_id) /
        NULLIF(COUNT(f_in.follower_id), 0), 1
    )                                                                 AS follow_back_rate_pct
FROM users u
LEFT JOIN follows f_in   ON u.user_id = f_in.following_id
LEFT JOIN follows f_out  ON u.user_id = f_out.follower_id
LEFT JOIN follows f_back ON u.user_id = f_back.following_id
                        AND f_back.follower_id = f_in.follower_id
                        AND EXISTS (
                            SELECT 1 FROM follows
                            WHERE follower_id = u.user_id
                              AND following_id = f_in.follower_id
                        )
GROUP BY u.user_id, u.username
ORDER BY followers DESC;

-- 7. Posts with high engagement from users with few followers (hidden gems)
SELECT
    u.username,
    LEFT(p.content, 80)  AS content_preview,
    p.like_count,
    p.comment_count,
    follower_stats.followers,
    ROUND(
        (p.like_count + p.comment_count * 2.0) /
        NULLIF(follower_stats.followers, 0), 2
    )                    AS engagement_ratio
FROM posts p
JOIN users u ON p.user_id = u.user_id
JOIN (
    SELECT following_id AS user_id, COUNT(*) AS followers
    FROM follows GROUP BY following_id
) follower_stats ON u.user_id = follower_stats.user_id
WHERE p.is_deleted = FALSE
  AND follower_stats.followers < 20          -- small following
  AND (p.like_count + p.comment_count) > 5  -- but decent engagement
ORDER BY engagement_ratio DESC;

-- 8. Recursive: list all users reachable from user 1 within 2 hops
WITH RECURSIVE follow_graph AS (
    -- Anchor: direct follows (hop 1)
    SELECT following_id AS user_id, 1 AS hops
    FROM follows WHERE follower_id = 1
    UNION
    -- Recursive: follows of follows (hop 2)
    SELECT f.following_id, fg.hops + 1
    FROM follows f
    JOIN follow_graph fg ON f.follower_id = fg.user_id
    WHERE fg.hops < 2
      AND f.following_id <> 1                -- don't include self
)
SELECT DISTINCT fg.user_id, u.username, MIN(fg.hops) AS min_hops
FROM follow_graph fg
JOIN users u ON fg.user_id = u.user_id
WHERE fg.user_id NOT IN (SELECT following_id FROM follows WHERE follower_id = 1) -- not already followed
GROUP BY fg.user_id, u.username
ORDER BY min_hops, u.username;

-- 9. Unread notification summary per user
SELECT
    u.username,
    COUNT(*) FILTER (WHERE n.type = 'like')    AS unread_likes,
    COUNT(*) FILTER (WHERE n.type = 'comment') AS unread_comments,
    COUNT(*) FILTER (WHERE n.type = 'follow')  AS unread_follows,
    COUNT(*)                                   AS total_unread
FROM notifications n
JOIN users u ON n.recipient_id = u.user_id
WHERE n.is_read = FALSE
GROUP BY u.user_id, u.username
ORDER BY total_unread DESC;

-- 10. Users who posted, got likes, but never liked anyone else (passive users)
SELECT u.username
FROM users u
WHERE EXISTS (SELECT 1 FROM posts p WHERE p.user_id = u.user_id AND NOT p.is_deleted)
  AND EXISTS (SELECT 1 FROM likes l
              JOIN posts p ON l.post_id = p.post_id
              WHERE p.user_id = u.user_id)
  AND NOT EXISTS (SELECT 1 FROM likes l WHERE l.user_id = u.user_id);
