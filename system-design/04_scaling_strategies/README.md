# System Design Module 04 — Scaling Strategies

> Scale from thousands to billions of records. Know replication, sharding, and partitioning cold.

---

## Learning Objectives

- Explain vertical vs horizontal scaling and their limits
- Design a read replica architecture for read-heavy workloads
- Choose a sharding strategy and justify it
- Apply table partitioning in PostgreSQL for large tables
- Discuss connection pooling and why it matters at scale

---

## 🎯 Interviewer Lens

Scaling questions are asked to test whether you can think beyond a single database server. Key angles:
1. **Read vs write scaling** — they use different strategies
2. **Sharding key selection** — hotspot avoidance is the trap
3. **Trade-offs** — cross-shard queries, resharding cost, operational complexity
4. **Partitioning vs sharding** — these are different things; interviewers often test if you know the distinction

---

## 1. Vertical vs Horizontal Scaling

### Vertical Scaling (Scale Up)

```
Current: 8 CPU, 32 GB RAM, 1 TB SSD
Upgrade: 32 CPU, 128 GB RAM, 8 TB SSD

Pros:  No code changes, no distributed complexity
Cons:  Hardware limit (~96 cores, ~12 TB RAM max)
       Single point of failure
       Expensive at the high end
       Requires downtime for upgrades
```

**When it's enough:** Single-node PostgreSQL handles ~10K–100K QPS for reads, ~5K–20K QPS for writes depending on workload. Most startups don't need to go beyond this.

### Horizontal Scaling (Scale Out)

```
Add more database servers, distribute the load across them.

For reads:   → Replication (add read replicas)
For writes:  → Sharding (partition data across nodes)
```

---

## 2. Replication — Scaling Reads

### Primary-Replica Architecture

```
                    ┌─────────────┐
  Writes ──────────►│   PRIMARY   │──────────────────────────┐
                    │  (leader)   │                          │
                    └──────┬──────┘                          │
                           │ WAL / binlog replication         │
              ┌────────────┼────────────┐                    │
              ▼            ▼            ▼                    ▼
        ┌──────────┐ ┌──────────┐ ┌──────────┐      ┌──────────────┐
Reads ─►│ Replica 1│ │ Replica 2│ │ Replica 3│      │  Replica     │
        │ (async)  │ │ (async)  │ │ (sync)   │      │  (geo: EU)   │
        └──────────┘ └──────────┘ └──────────┘      └──────────────┘
```

### Replication Types

| Type | Durability | Latency | Use Case |
|------|-----------|---------|---------|
| **Synchronous** | Strongest (zero loss) | High (waits for replica ACK) | Financial, audit |
| **Asynchronous** | Lag possible | Lowest | Read scaling, analytics |
| **Semi-synchronous** | At least one replica confirms | Medium | Balance of both |

```sql
-- PostgreSQL: configure synchronous standby
-- postgresql.conf on primary:
synchronous_standby_names = 'replica1'   -- wait for replica1 to confirm

-- Check replication lag
SELECT
    client_addr,
    state,
    sent_lsn,
    write_lsn,
    flush_lsn,
    replay_lsn,
    write_lag,
    flush_lag,
    replay_lag
FROM pg_stat_replication;
```

### Application-Level Read/Write Splitting

```python
# Route reads to replicas, writes to primary
import psycopg2

primary_conn   = psycopg2.connect("host=primary-db ...")
replica_conn_1 = psycopg2.connect("host=replica1-db ...")
replica_conn_2 = psycopg2.connect("host=replica2-db ...")

def get_user(user_id):
    # Read from replica (may be slightly stale — acceptable)
    cursor = replica_conn_1.cursor()
    cursor.execute("SELECT * FROM users WHERE id = %s", (user_id,))
    return cursor.fetchone()

def update_user(user_id, data):
    # Write always goes to primary
    cursor = primary_conn.cursor()
    cursor.execute("UPDATE users SET ... WHERE id = %s", (user_id,))
    primary_conn.commit()
```

---

## 3. Sharding — Scaling Writes

Sharding splits data horizontally across multiple servers. Each shard holds a subset of rows.

```
Without sharding:
  Server A:  users table (100M rows)

With sharding (4 shards):
  Shard 0:  users where user_id % 4 = 0  (25M rows)
  Shard 1:  users where user_id % 4 = 1  (25M rows)
  Shard 2:  users where user_id % 4 = 2  (25M rows)
  Shard 3:  users where user_id % 4 = 3  (25M rows)
```

### Sharding Strategies

#### 1. Hash Sharding (Modulo)

```
shard_id = hash(shard_key) % num_shards

Pros:  Even distribution of data
Cons:  Resharding is expensive (all keys move when num_shards changes)
       Cross-shard queries require scatter-gather
```

#### 2. Range Sharding

```
Shard 0:  user_id 1 – 25,000,000
Shard 1:  user_id 25,000,001 – 50,000,000
Shard 2:  user_id 50,000,001 – 75,000,000
Shard 3:  user_id 75,000,001 – 100,000,000

Pros:  Range queries stay on one shard; resharding adds shards to the end
Cons:  Hotspot risk (new users always go to last shard)
```

#### 3. Directory-Based Sharding

```
Shard lookup table:
  user_id → shard_id

Pros:  Flexible; can move any row to any shard
Cons:  Lookup table is a single point of failure; extra hop per query
```

#### 4. Consistent Hashing (Best for Growth)

```
Ring of 360°:
  Shard A: 0°   – 90°
  Shard B: 90°  – 180°
  Shard C: 180° – 270°
  Shard D: 270° – 360°

hash(user_id) % 360 → maps to a position on the ring → maps to a shard

Adding a new shard: only the adjacent shard's data moves (not all of it)
Removing a shard:   only that shard's data redistributes to neighbors
```

This is what **Redis Cluster**, **DynamoDB**, and **Cassandra** use internally.

### Choosing a Shard Key — The Critical Decision

| Shard Key Quality | Good | Bad |
|-------------------|------|-----|
| **Cardinality** | Many unique values | Few values (gender, status) |
| **Distribution** | Even distribution | Hotspot (celebrity users get all traffic) |
| **Colocation** | Related data on same shard | Joins across shards |
| **Immutability** | Never changes | Changes require data movement |

```
✅ Good shard keys:  user_id, customer_id, tenant_id (for SaaS)
❌ Bad shard keys:   created_at (all new writes to last shard)
                     country (US gets 80% of traffic)
                     status (active vs inactive — all writes to 'active' shard)
```

### Sharding Trade-offs

```
Problems sharding creates:

1. Cross-shard queries (scatter-gather)
   SELECT AVG(salary) FROM employees  →  must query ALL shards, aggregate client-side

2. Cross-shard transactions
   Transfer money between user_id 101 (shard 0) and user_id 204 (shard 2)
   →  Requires distributed transaction (2-phase commit, or saga pattern)

3. Hot shard problem
   Famous user with 100M followers → all reads go to their shard
   Fix: duplicate hot data to multiple shards, or use CDN

4. Schema changes
   ALTER TABLE on 100 shards → must be run on all shards, potentially with downtime
```

---

## 4. Table Partitioning (Within a Single Node)

**Partitioning ≠ Sharding.**
- **Sharding:** data split across multiple servers
- **Partitioning:** data split across multiple tables/files on one server (or transparently across nodes in PostgreSQL)

```sql
-- Range partitioning by date (most common)
CREATE TABLE orders (
    order_id    BIGINT,
    customer_id INT,
    order_date  DATE NOT NULL,
    total       NUMERIC(10,2)
) PARTITION BY RANGE (order_date);

CREATE TABLE orders_2022 PARTITION OF orders
    FOR VALUES FROM ('2022-01-01') TO ('2023-01-01');

CREATE TABLE orders_2023 PARTITION OF orders
    FOR VALUES FROM ('2023-01-01') TO ('2024-01-01');

CREATE TABLE orders_2024 PARTITION OF orders
    FOR VALUES FROM ('2024-01-01') TO ('2025-01-01');

-- Query planner automatically routes to correct partition
EXPLAIN SELECT * FROM orders WHERE order_date BETWEEN '2024-01-01' AND '2024-03-31';
-- Shows: "Append" with only "orders_2024" — all other partitions pruned!

-- List partitioning by region
CREATE TABLE users (
    user_id INT,
    region  VARCHAR(10) NOT NULL,
    name    VARCHAR(100)
) PARTITION BY LIST (region);

CREATE TABLE users_us  PARTITION OF users FOR VALUES IN ('US');
CREATE TABLE users_eu  PARTITION OF users FOR VALUES IN ('EU');
CREATE TABLE users_apac PARTITION OF users FOR VALUES IN ('APAC');

-- Hash partitioning for even distribution
CREATE TABLE events (
    event_id  BIGINT,
    user_id   INT,
    payload   JSONB
) PARTITION BY HASH (user_id);

CREATE TABLE events_0 PARTITION OF events FOR VALUES WITH (MODULUS 4, REMAINDER 0);
CREATE TABLE events_1 PARTITION OF events FOR VALUES WITH (MODULUS 4, REMAINDER 1);
CREATE TABLE events_2 PARTITION OF events FOR VALUES WITH (MODULUS 4, REMAINDER 2);
CREATE TABLE events_3 PARTITION OF events FOR VALUES WITH (MODULUS 4, REMAINDER 3);
```

### When to Partition

- Table exceeds 10–50 GB and queries filter on partition key
- You need to drop old data quickly (`DROP TABLE orders_2020` = instant vs `DELETE` = slow)
- You want parallel query execution across partitions

---

## 5. Connection Pooling

Without pooling, every API request opens a new DB connection (expensive: ~5–10ms + memory).

```
Without pooling (bad at scale):
  1000 concurrent requests → 1000 database connections → PostgreSQL overloaded

With PgBouncer pooling:
  1000 concurrent requests → PgBouncer → 50 actual DB connections

                  ┌───────────┐
  App servers ────►           │
  (1000 req)  ────►  PgBouncer├──── 50 DB connections ────► PostgreSQL
              ────►           │
                  └───────────┘
```

```ini
# pgbouncer.ini
[databases]
interview_prep = host=localhost port=5432 dbname=interview_prep

[pgbouncer]
listen_port = 6432
pool_mode = transaction   # transaction pooling (most efficient)
max_client_conn = 1000    # max incoming connections
default_pool_size = 50    # actual DB connections
```

**Pool modes:**
- `session:` connection held for entire client session (least efficient)
- `transaction:` connection held only during a transaction (recommended)
- `statement:` connection held per statement (no multi-statement transactions)

---

## 6. Read vs Write Scaling Summary

| Bottleneck | Strategy | Tool |
|-----------|---------|------|
| Too many reads | Read replicas | PostgreSQL streaming replication |
| Reads still slow | Caching layer | Redis (cache-aside) |
| Too many writes | Sharding | Vitess (MySQL), Citus (PostgreSQL) |
| Table too large | Partitioning | PostgreSQL native partitioning |
| Too many connections | Connection pooling | PgBouncer, pgpool-II |
| Cross-region latency | Geo-replication | CockroachDB, Spanner, Cassandra |

---

## Interview Insights

- **Partition ≠ Shard** — get this right; interviewers test it
- **Shard key selection** is the most important decision in sharding; walk through good vs bad keys
- **"Start with one server, add replicas, then shard"** — this is the correct evolution path; premature sharding is expensive
- **Hot shard** is the first follow-up after sharding strategy — always address it
- **Consistent hashing** is impressive to mention — shows you know how real distributed systems avoid massive data movement on scaling
- **Connection pooling** is often overlooked — mentioning PgBouncer shows operational maturity
