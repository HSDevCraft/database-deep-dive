# Project 04 — Social Media Database

> **Level:** Advanced | **Tech:** PostgreSQL | **Focus:** Graph-like queries, recursive CTEs, denormalization, feed algorithms

---

## Project Overview

A social media platform database — users, posts, follows, likes, comments, hashtags, and notifications. Social networks are a favourite schema in senior SQL interviews because they combine recursive queries (mutual follows, shortest path), aggregation (feed ranking), and denormalization trade-offs.

**Portfolio value:** Shows advanced query patterns (recursive CTE for follow-graph traversal, self-joins for mutual connections, feed ranking with window functions) and understanding of scale trade-offs.

---

## Schema

```
users ──< follows (user ↔ user)
      ──< posts ──< comments
              ──< likes
              ──< post_tags ──> hashtags
      ──< notifications
```

→ [schema.sql](./schema.sql)  
→ [seed.sql](./seed.sql)  
→ [queries.sql](./queries.sql)

---

## Key Interview Queries Included

1. **Mutual followers** — users who follow each other (bidirectional follow check)
2. **Friends of friends** — 2-hop connections not yet followed (recommendation)
3. **Feed query** — posts from followed users, ranked by score (recency + popularity)
4. **Most followed users** (influencers)
5. **Trending hashtags** (last 24h / 7d)
6. **User engagement rate** (likes + comments / followers)
7. **Posts with no engagement** (dead content)
8. **Follow-back rate** per user
9. **Recursive: follow depth** — shortest path between two users
10. **Viral posts** — posts whose likes grew fastest in 24h

---

## Setup

```bash
psql -h localhost -U postgres -c "CREATE DATABASE social_db;"
psql -h localhost -U postgres -d social_db -f schema.sql
psql -h localhost -U postgres -d social_db -f seed.sql
psql -h localhost -U postgres -d social_db -f queries.sql
```
