-- =============================================================================
-- Project 04: Social Media Database — Schema
-- Database: PostgreSQL 16
-- =============================================================================

CREATE TABLE IF NOT EXISTS users (
    user_id       SERIAL PRIMARY KEY,
    username      VARCHAR(50) UNIQUE NOT NULL,
    display_name  VARCHAR(150),
    bio           TEXT,
    avatar_url    VARCHAR(500),
    created_at    TIMESTAMP DEFAULT NOW(),
    is_verified   BOOLEAN DEFAULT FALSE,
    is_active     BOOLEAN DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS follows (
    follower_id   INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    following_id  INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    followed_at   TIMESTAMP DEFAULT NOW(),
    PRIMARY KEY   (follower_id, following_id),
    CHECK         (follower_id <> following_id)  -- can't follow yourself
);

CREATE TABLE IF NOT EXISTS posts (
    post_id       BIGSERIAL PRIMARY KEY,
    user_id       INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    content       TEXT NOT NULL,
    media_url     VARCHAR(500),
    created_at    TIMESTAMP DEFAULT NOW(),
    updated_at    TIMESTAMP,
    is_deleted    BOOLEAN DEFAULT FALSE,
    like_count    INT DEFAULT 0,   -- denormalized counter for feed performance
    comment_count INT DEFAULT 0    -- denormalized counter
);

CREATE TABLE IF NOT EXISTS likes (
    user_id       INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    post_id       BIGINT NOT NULL REFERENCES posts(post_id) ON DELETE CASCADE,
    liked_at      TIMESTAMP DEFAULT NOW(),
    PRIMARY KEY   (user_id, post_id)
);

CREATE TABLE IF NOT EXISTS comments (
    comment_id    BIGSERIAL PRIMARY KEY,
    post_id       BIGINT NOT NULL REFERENCES posts(post_id) ON DELETE CASCADE,
    user_id       INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    parent_id     BIGINT REFERENCES comments(comment_id),  -- nested replies
    content       TEXT NOT NULL,
    created_at    TIMESTAMP DEFAULT NOW(),
    is_deleted    BOOLEAN DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS hashtags (
    hashtag_id    SERIAL PRIMARY KEY,
    tag           VARCHAR(100) UNIQUE NOT NULL  -- without the # symbol
);

CREATE TABLE IF NOT EXISTS post_tags (
    post_id       BIGINT NOT NULL REFERENCES posts(post_id) ON DELETE CASCADE,
    hashtag_id    INT NOT NULL REFERENCES hashtags(hashtag_id),
    PRIMARY KEY   (post_id, hashtag_id)
);

CREATE TABLE IF NOT EXISTS notifications (
    notif_id      BIGSERIAL PRIMARY KEY,
    recipient_id  INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    actor_id      INT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    type          VARCHAR(30) NOT NULL CHECK (type IN ('like','comment','follow','mention')),
    post_id       BIGINT REFERENCES posts(post_id) ON DELETE CASCADE,
    is_read       BOOLEAN DEFAULT FALSE,
    created_at    TIMESTAMP DEFAULT NOW()
);

-- Performance indexes
CREATE INDEX idx_follows_following  ON follows(following_id);
CREATE INDEX idx_follows_follower   ON follows(follower_id);
CREATE INDEX idx_posts_user_time    ON posts(user_id, created_at DESC);
CREATE INDEX idx_posts_created      ON posts(created_at DESC) WHERE is_deleted = FALSE;
CREATE INDEX idx_likes_post         ON likes(post_id);
CREATE INDEX idx_comments_post      ON comments(post_id) WHERE is_deleted = FALSE;
CREATE INDEX idx_post_tags_hashtag  ON post_tags(hashtag_id);
CREATE INDEX idx_notifs_recipient   ON notifications(recipient_id, is_read, created_at DESC);
