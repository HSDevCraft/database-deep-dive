# NoSQL Module 02 — Redis

> In-memory data structure store. Know the data types, caching patterns, and when Redis is essential.

---

## Learning Objectives

- Use Redis data structures for real-world caching and messaging patterns
- Implement cache-aside, write-through, and pub/sub patterns
- Set expiry strategies and eviction policies
- Know when Redis complements SQL/MongoDB vs when it replaces them

---

## 🎯 Interviewer Lens

Redis interviews focus on:
1. **Right data structure** — using the right Redis type for the problem
2. **Cache patterns** — cache-aside vs write-through vs write-behind
3. **Eviction policies** — what happens when Redis runs out of memory?
4. **Atomic operations** — using INCR, SETNX, MULTI/EXEC for correctness
5. **System design** — "where would you add Redis in this architecture?"

---

## 1. Redis Data Types

### String — The Basic Building Block

```bash
# SET and GET
SET user:1:name "Alice Cooper"
GET user:1:name                # "Alice Cooper"

# With expiry (TTL) — critical for caching
SET session:abc123 "user_data_json" EX 3600    # expires in 1 hour
SET session:abc123 "user_data_json" PX 3600000  # in milliseconds
SETEX session:abc123 3600 "user_data_json"      # older syntax

# Check TTL
TTL session:abc123     # seconds remaining (-1 = no expiry, -2 = not exists)

# Atomic increment / decrement (no race conditions)
SET page:home:views 0
INCR page:home:views      # 1
INCR page:home:views      # 2
INCRBY page:home:views 10 # 12
DECR page:home:views      # 11

# Counters with window (rate limiting pattern)
SET rate:user:123 0
INCR rate:user:123
EXPIRE rate:user:123 60   # window of 60 seconds
```

### Hash — Object Storage

```bash
# Store a user object as a hash (better than JSON string for partial updates)
HSET user:1 name "Alice" email "alice@co.com" age 30 city "NYC"

# Get individual field
HGET user:1 name       # "Alice"
HGET user:1 email      # "alice@co.com"

# Get all fields
HGETALL user:1
# 1) "name"   2) "Alice"
# 3) "email"  4) "alice@co.com"
# 5) "age"    6) "30"
# 7) "city"   8) "NYC"

# Get multiple fields
HMGET user:1 name email   # ["Alice", "alice@co.com"]

# Update one field without replacing the whole object
HSET user:1 city "Chicago"

# Increment a hash field
HINCRBY user:1 age 1   # 31

# Field existence
HEXISTS user:1 name    # 1 (true)
HEXISTS user:1 phone   # 0 (false)

# Delete a field
HDEL user:1 age

# Count fields
HLEN user:1   # 3
```

### List — Queue and Stack

```bash
# Push (LPUSH = push to front, RPUSH = push to back)
RPUSH queue:emails "email1" "email2" "email3"   # [email1, email2, email3]
LPUSH queue:emails "email0"                      # [email0, email1, email2, email3]

# Pop
LPOP queue:emails    # removes and returns "email0" (FIFO queue with RPUSH+LPOP)
RPOP queue:emails    # removes and returns "email3" (stack with RPUSH+RPOP)

# Blocking pop (wait for new item — consumer pattern)
BLPOP queue:emails 30    # blocks up to 30 seconds for new item

# Range / peek
LRANGE queue:emails 0 -1   # all elements
LRANGE queue:emails 0 2    # first 3 elements

# Length
LLEN queue:emails

# Trim (keep only last 1000 items — log rotation pattern)
LTRIM log:events 0 999
```

### Set — Unique Membership

```bash
# Add members
SADD tags:post:1 "redis" "database" "caching" "nosql"
SADD tags:post:2 "database" "sql" "postgresql"

# Check membership
SISMEMBER tags:post:1 "redis"    # 1 (true)
SISMEMBER tags:post:1 "python"   # 0 (false)

# All members
SMEMBERS tags:post:1

# Set operations (extremely useful for social graph queries)
SINTER tags:post:1 tags:post:2   # intersection: ["database"]
SUNION tags:post:1 tags:post:2   # union: all unique tags
SDIFF  tags:post:1 tags:post:2   # difference: in post:1 but not post:2

# Cardinality
SCARD tags:post:1    # 4

# Random member (shuffle/sampling)
SRANDMEMBER tags:post:1 3   # 3 random members
```

### Sorted Set — Leaderboard and Ranking

```bash
# Add with score
ZADD leaderboard 95.5 "alice"
ZADD leaderboard 87.2 "bob"
ZADD leaderboard 99.1 "carol"
ZADD leaderboard 72.8 "dave"

# Get rank (0-indexed, lowest score = rank 0)
ZRANK leaderboard "alice"    # 2 (0=dave, 1=bob, 2=alice, 3=carol)
ZREVRANK leaderboard "alice" # 1 (highest score = rank 0)

# Get score
ZSCORE leaderboard "alice"   # 95.5

# Get top 3 (highest scores)
ZREVRANGE leaderboard 0 2 WITHSCORES
# 1) "carol" 2) "99.1"
# 3) "alice" 4) "95.5"
# 5) "bob"   6) "87.2"

# Get by score range
ZRANGEBYSCORE leaderboard 80 100 WITHSCORES   # scores 80-100
ZREVRANGEBYSCORE leaderboard 100 80           # reverse

# Increment score (atomic)
ZINCRBY leaderboard 5.0 "bob"   # bob's score = 92.2

# Cardinality
ZCARD leaderboard    # 4

# Remove by rank (keep only top 100)
ZREMRANGEBYRANK leaderboard 0 -101   # remove all except top 100
```

---

## 2. Key Patterns and Naming Conventions

```bash
# Key naming: type:id:field
user:1:profile          # user object
session:abc123          # session token
cache:product:42        # cached product
rate:user:123           # rate limit counter
leaderboard:global      # sorted set leaderboard
queue:email:outbound    # email queue
pubsub:notifications    # pub/sub channel

# Key patterns for namespace scanning (use sparingly — SCAN not KEYS)
SCAN 0 MATCH "user:*" COUNT 100   # safe cursor-based scan
```

---

## 3. Caching Patterns

### Cache-Aside (Lazy Loading) — Most Common

```python
def get_user(user_id):
    # 1. Check cache first
    cached = redis.get(f"user:{user_id}")
    if cached:
        return json.loads(cached)  # cache hit

    # 2. Cache miss — fetch from DB
    user = db.query("SELECT * FROM users WHERE id = %s", user_id)

    # 3. Store in cache with TTL
    redis.setex(f"user:{user_id}", 3600, json.dumps(user))

    return user
```

**Pros:** Only caches what's actually requested; DB is source of truth  
**Cons:** Cache miss on first request; risk of stale data

### Write-Through — Synchronous Update

```python
def update_user(user_id, data):
    # 1. Update DB first
    db.execute("UPDATE users SET ... WHERE id = %s", user_id)

    # 2. Immediately update cache
    redis.setex(f"user:{user_id}", 3600, json.dumps(data))
```

**Pros:** Cache always in sync; no stale reads  
**Cons:** Write latency increases; cache may hold data never read

### Write-Behind (Write-Back) — Asynchronous

```python
def update_user(user_id, data):
    # 1. Update cache immediately (fast response to user)
    redis.setex(f"user:{user_id}", 3600, json.dumps(data))

    # 2. Enqueue DB write asynchronously
    queue.push({"action": "update_user", "id": user_id, "data": data})
```

**Pros:** Lowest write latency; batches DB writes  
**Cons:** Risk of data loss if Redis goes down before DB write

---

## 4. Rate Limiting

```python
def is_rate_limited(user_id, limit=100, window=60):
    key = f"rate:{user_id}"
    current = redis.incr(key)
    if current == 1:
        redis.expire(key, window)  # set TTL on first request
    return current > limit

# Sliding window with sorted set (more accurate)
def sliding_window_rate_limit(user_id, limit=100, window=60):
    key = f"rate:sliding:{user_id}"
    now = time.time()
    pipe = redis.pipeline()
    pipe.zremrangebyscore(key, 0, now - window)  # remove old entries
    pipe.zadd(key, {str(now): now})              # add current request
    pipe.zcard(key)                               # count requests in window
    pipe.expire(key, window)
    results = pipe.execute()
    return results[2] > limit  # True if rate limited
```

---

## 5. Pub/Sub — Messaging

```bash
# Publisher
PUBLISH notifications "{'user_id': 1, 'message': 'New follower!'}"

# Subscriber (blocks waiting for messages)
SUBSCRIBE notifications

# Pattern subscribe
PSUBSCRIBE notifications:*   # matches notifications:email, notifications:push, etc.
```

---

## 6. Distributed Locking

```bash
# Acquire lock (SET NX = set only if Not eXists)
SET lock:resource:1 "unique_lock_value" NX EX 30

# Release lock (check value first to avoid releasing someone else's lock)
# Use Lua script for atomicity:
# if redis.call('get', KEYS[1]) == ARGV[1] then
#     return redis.call('del', KEYS[1])
# end
```

---

## 7. Transactions — MULTI/EXEC

```bash
# Atomic block (all or nothing)
MULTI
    INCR inventory:product:1
    DECR user:1:credits
EXEC     # runs both atomically
DISCARD  # cancel the transaction
```

---

## 8. Eviction Policies

When Redis reaches `maxmemory`, it evicts keys based on policy:

| Policy | Behavior | Best For |
|--------|----------|---------|
| `noeviction` | Return error on new writes | Data that must not be lost |
| `allkeys-lru` | Evict least recently used (any key) | General cache |
| `volatile-lru` | Evict LRU among keys with TTL | Mixed cache + persistent data |
| `allkeys-lfu` | Evict least frequently used (any key) | Cache with unequal access patterns |
| `volatile-ttl` | Evict key closest to expiry | Natural TTL-based cache |
| `allkeys-random` | Evict random key | Rare; use LRU instead |

```bash
# Check current policy
CONFIG GET maxmemory-policy

# Set policy
CONFIG SET maxmemory-policy allkeys-lru
```

---

## Interview Insights

- **"Where would you add caching?"** — Identify: expensive DB queries, hot data (user sessions, product catalog), rate limiting, leaderboards
- **Cache invalidation** is one of the "two hard problems in CS" — discuss TTL vs event-driven invalidation
- **Sorted Set** is the go-to for leaderboards — O(log n) for inserts and rank lookups
- **INCR is atomic** — Redis is single-threaded for commands, so INCR never races
- **Redis persistence:** RDB (point-in-time snapshots) vs AOF (append-only log). Redis is NOT just a cache — it's a database with optional persistence
- **Redis Cluster** for horizontal scaling (sharding across nodes), Redis Sentinel for high availability (replication + auto-failover)
