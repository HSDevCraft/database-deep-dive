# NoSQL Module 03 — SQL vs NoSQL: Decision Framework

> The most important architectural decision in data systems. Know when to use which and why.

---

## 🎯 Interviewer Lens

"Would you use SQL or NoSQL for X?" is a system design staple. The wrong answer is picking one based on familiarity. The right answer articulates trade-offs across:
- **Data structure** (relational vs hierarchical)
- **Query patterns** (ad-hoc vs known access paths)
- **Scale requirements** (vertical vs horizontal)
- **Consistency requirements** (ACID vs eventual)
- **Team expertise and tooling**

---

## Comparison Matrix

| Dimension | SQL (PostgreSQL) | Document (MongoDB) | Key-Value (Redis) | Wide-Column (Cassandra) |
|-----------|-----------------|-------------------|-------------------|-------------------------|
| **Schema** | Fixed, enforced | Flexible, optional | None | Semi-structured |
| **Query language** | SQL (expressive) | MQL + pipeline | Commands only | CQL (SQL-like) |
| **Joins** | Native, efficient | Manual ($lookup) | None | None |
| **ACID** | Full | Multi-doc (v4+) | Single cmd atomic | Tunable |
| **Scale** | Vertical + read replicas | Horizontal sharding | Horizontal | Built for horizontal |
| **Write throughput** | Medium | High | Very high | Very high |
| **Read patterns** | Any (flexible SQL) | Known access paths | Key lookup only | Known access paths |
| **Analytics** | Excellent | Limited | No | Limited |
| **Consistency** | Strong | Tunable | Strong (single node) | Tunable (eventual default) |
| **Best for** | OLTP, analytics | Catalogs, content | Cache, sessions | Time-series, events |

---

## CAP Theorem in Practice

```
         Consistency
              /\
             /  \
            /    \
           /      \
    CA ---+--------+--- CP
          |        |
          |        |
    AP ---+--------+
              AP

CA: PostgreSQL, MySQL (no partition tolerance in distributed)
CP: HBase, Zookeeper, MongoDB (with majority write concern)
AP: Cassandra, DynamoDB, CouchDB
```

| System | CAP Choice | What you give up |
|--------|-----------|-----------------|
| PostgreSQL | CA | Partition tolerance (can't distribute easily) |
| MongoDB (w:majority) | CP | Availability during network partition |
| Cassandra | AP | Strong consistency (eventual by default) |
| DynamoDB | AP (default) | Consistency (or use strongly consistent reads) |
| Redis (cluster) | CP | Availability on partition |

---

## Decision Framework — Use This in Interviews

### Step 1: Characterize the data

```
Is data relational? (entities with relationships between them)
  → YES: Start with SQL
  → NO:  What is the natural shape?
         - Document (orders with items, posts with comments) → MongoDB
         - Key-value (sessions, cache, counters) → Redis
         - Time-series (metrics, events) → InfluxDB / TimescaleDB / Cassandra
         - Graph (social network, fraud detection) → Neo4j
```

### Step 2: Characterize the query patterns

```
Do you need arbitrary ad-hoc queries?
  → YES: SQL (window functions, joins, aggregations)
  → NO:  Access by known keys → NoSQL often faster

Do you need aggregations / reporting?
  → YES: SQL or add a data warehouse (BigQuery, Snowflake)
  → NO:  Continue NoSQL evaluation
```

### Step 3: Characterize the scale

```
Writes < 10k/sec and reads < 100k/sec?
  → SQL works fine with good indexing

Writes > 10k/sec or need to span many machines?
  → Consider Cassandra, DynamoDB, or MongoDB with sharding

Need microsecond latency on known keys?
  → Redis in front of your primary store
```

### Step 4: Characterize consistency requirements

```
Financial transactions, inventory, order processing?
  → Strong ACID: PostgreSQL
  → Compromise → DynamoDB with transactions

Social feeds, analytics, recommendations?
  → Eventual consistency acceptable: Cassandra, MongoDB
  → Redis for real-time counters with acceptable slight inaccuracy
```

---

## Real-World System Design Examples

### E-Commerce Platform

```
PostgreSQL:  Orders, payments, inventory (ACID critical)
MongoDB:     Product catalog (flexible attributes, many categories)
Redis:       Sessions, cart, product page cache, rate limiting
Elasticsearch: Product search (full-text, faceted search)
```

### Social Media (Twitter/Instagram-like)

```
PostgreSQL:  User accounts, relationships (followers/following)
Cassandra:   Tweets/posts (high write throughput, time-ordered)
Redis:       Timeline cache, trending topics (sorted sets), session tokens
MongoDB:     User profiles, media metadata (flexible schema)
Elasticsearch: Content search, hashtag search
```

### Ride-Sharing (Uber-like)

```
PostgreSQL:  Trips history, payments, driver/rider accounts
Redis:       Driver locations (geo sorted sets), surge pricing counters
Cassandra:   Real-time GPS event stream (millions of location updates/sec)
MongoDB:     Driver documents (flexible attributes, embedded ratings)
```

### Analytics / BI Platform

```
PostgreSQL / MySQL:     Operational data (source of truth)
BigQuery / Snowflake:   Analytical queries (OLAP, star schema, petabyte scale)
Redis:                  Dashboard cache (pre-computed metrics)
Kafka:                  Event streaming between systems
```

---

## Normalization vs Denormalization Trade-offs

| Approach | Pros | Cons | Use When |
|----------|------|------|----------|
| **Normalized (SQL)** | No redundancy, easy updates, referential integrity | Joins required for reads | OLTP, frequently updated data |
| **Denormalized (embed)** | Single document read, no joins | Data duplication, harder updates | Read-heavy, rarely updated |
| **Hybrid** | Best of both for critical paths | Complexity | Most production systems |

---

## Polyglot Persistence Pattern

Most large-scale systems use multiple databases for different concerns:

```
User Request
     │
     ▼
[API Server]
     │
     ├──► Redis (session / cache / rate limit)           ← microseconds
     │
     ├──► PostgreSQL (transactional operations)           ← milliseconds
     │
     ├──► MongoDB (flexible document store)              ← milliseconds
     │
     ├──► Elasticsearch (full-text search)               ← milliseconds
     │
     └──► Cassandra (high-write event stream)            ← milliseconds


[Batch Pipeline]
     │
     ├──► Kafka (event streaming between services)
     │
     └──► BigQuery / Snowflake (analytics warehouse)     ← seconds/minutes
```

---

## Interview Answer Template

When asked "SQL or NoSQL for X?":

> "My decision depends on three things: the data model, the query patterns, and the scale requirements.
>
> For [scenario], the data is [relational/hierarchical/key-value], the dominant access pattern is [description], and we need [strong consistency / eventual consistency / high write throughput].
>
> Based on that, I'd use [database] as the primary store because [reason]. I'd also add [Redis/Elasticsearch] as a complementary store for [caching/search] because [reason].
>
> The trade-off is [what we give up], and I'd accept it because [business justification]."

---

## Quick Reference

| Use Case | Best Choice | Why |
|----------|-------------|-----|
| Banking transactions | PostgreSQL | ACID, foreign keys |
| Product catalog | MongoDB | Variable attributes per category |
| User sessions | Redis | Sub-millisecond lookup, TTL |
| Leaderboard | Redis Sorted Set | O(log n) rank operations |
| Social graph | Neo4j / PostgreSQL | Graph traversal |
| Time-series metrics | InfluxDB / TimescaleDB | Optimized for time ordering |
| Full-text search | Elasticsearch | Inverted index, relevance ranking |
| Large-scale event log | Cassandra | Sequential writes, partitioned by time |
| Config / small data | Redis / etcd | Simple key-value, fast |
| ML feature store | Redis / Feast | Fast feature retrieval |

---

## Interview Insights

- **"It depends"** is the right opening — but always follow up with the decision criteria
- **Consistency vs availability** is the core trade-off most interviewers want to hear about
- **Never say "NoSQL is faster"** — SQL with good indexes often beats MongoDB for simple lookups; it depends on the workload
- **Multi-model databases** (PostgreSQL with JSONB, CockroachDB) blur the line — mention these as pragmatic middle grounds
- **Operational complexity** is a real factor — a team that only knows PostgreSQL should not adopt Cassandra prematurely
