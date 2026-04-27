# NoSQL Cheatsheet — MongoDB + Redis Quick Reference

---

## MongoDB Quick Reference

### CRUD Operations

```javascript
// INSERT
db.col.insertOne({ field: "value", nested: { a: 1 } })
db.col.insertMany([{ ... }, { ... }])

// FIND
db.col.find({})                                      // all docs
db.col.find({ status: "active" })                    // WHERE status='active'
db.col.find({ age: { $gt: 25 } })                   // WHERE age > 25
db.col.find({ $or: [{ a: 1 }, { b: 2 }] })          // WHERE a=1 OR b=2
db.col.findOne({ _id: ObjectId("...") })             // SELECT * LIMIT 1

// Projection (1=include, 0=exclude, don't mix except _id)
db.col.find({}, { name: 1, email: 1, _id: 0 })

// Sort, limit, skip
db.col.find().sort({ salary: -1 }).limit(10).skip(20)

// UPDATE
db.col.updateOne({ _id: id }, { $set: { status: "done" } })
db.col.updateMany({ status: "pending" }, { $set: { priority: "high" } })
db.col.findOneAndUpdate({ _id: id }, { $inc: { views: 1 } }, { returnDocument: "after" })

// UPSERT (insert if not found)
db.col.updateOne({ email: "a@b.com" }, { $set: { name: "Alice" } }, { upsert: true })

// DELETE
db.col.deleteOne({ _id: id })
db.col.deleteMany({ status: "cancelled", date: { $lt: new Date("2023-01-01") } })
```

### Query Operators

```javascript
// Comparison
$eq, $ne, $gt, $gte, $lt, $lte
{ age: { $in: [18, 19, 20] } }
{ status: { $nin: ["banned", "deleted"] } }

// Logical
{ $and: [{ a: 1 }, { b: 2 }] }
{ $or: [{ a: 1 }, { b: 2 }] }
{ field: { $not: { $gt: 100 } } }

// Array
{ tags: "mongodb" }                              // array contains element
{ tags: { $all: ["mongodb", "nosql"] } }        // contains ALL
{ items: { $elemMatch: { qty: { $gt: 2 } } } }  // element matches condition
{ items: { $size: 3 } }                         // array has exactly 3 elements

// Field
{ manager: { $exists: true } }
{ age: { $type: "int" } }

// Text search (requires text index)
{ $text: { $search: "laptop wireless" } }
```

### Aggregation Pipeline

```javascript
db.col.aggregate([
    { $match: { status: "active" } },               // WHERE
    { $group: {
        _id: "$category",
        count: { $sum: 1 },                         // COUNT(*)
        total: { $sum: "$price" },                  // SUM(price)
        avg: { $avg: "$price" },                    // AVG(price)
        max: { $max: "$price" }                     // MAX(price)
    }},
    { $sort: { total: -1 } },                       // ORDER BY total DESC
    { $limit: 10 },                                 // LIMIT 10
    { $skip: 0 },                                   // OFFSET
    { $project: { _id: 0, category: "$_id", total: 1 } }, // SELECT
    { $lookup: {                                    // JOIN
        from: "categories",
        localField: "category_id",
        foreignField: "_id",
        as: "category_info"
    }},
    { $unwind: "$items" },                          // flatten array → one doc per element
    { $addFields: { total_with_tax: { $multiply: ["$total", 1.1] } } },
    { $facet: {                                     // multiple pipelines in one pass
        "by_status": [{ $group: { _id: "$status", n: { $sum: 1 } } }],
        "totals": [{ $group: { _id: null, revenue: { $sum: "$amount" } } }]
    }}
])
```

### Indexes

```javascript
db.col.createIndex({ field: 1 })               // ascending
db.col.createIndex({ field: -1 })              // descending
db.col.createIndex({ a: 1, b: -1 })           // compound
db.col.createIndex({ email: 1 }, { unique: true })
db.col.createIndex({ name: "text" })           // text search
db.col.createIndex({ created_at: 1 }, { expireAfterSeconds: 3600 })  // TTL
db.col.createIndex({ location: "2dsphere" })   // geospatial
db.col.getIndexes()
db.col.dropIndex("index_name")
db.col.find({}).explain("executionStats")      // query plan
```

### Embedding vs Referencing

| | Embed | Reference |
|-|-------|-----------|
| Access pattern | Always together | Independent |
| Relationship | 1-to-few | 1-to-many |
| Cardinality | Bounded (< ~100) | Unbounded |
| Updates | Subdoc changes → update parent | Independent updates |

---

## Redis Quick Reference

### Data Types and Commands

```bash
# STRING — simple values, counters, sessions
SET key value [EX seconds] [NX]
GET key
DEL key
INCR key / INCRBY key n / DECR key
TTL key    # -1=no expiry, -2=not found
EXPIRE key seconds
SETNX key value   # set if Not eXists (distributed lock primitive)
MSET k1 v1 k2 v2 / MGET k1 k2    # bulk operations

# HASH — object storage
HSET hash field value [field value ...]
HGET hash field / HGETALL hash / HMGET hash f1 f2
HINCRBY hash field n
HDEL hash field
HEXISTS hash field / HLEN hash

# LIST — queue/stack
RPUSH list val1 val2   # push to tail
LPUSH list val         # push to head
LPOP / RPOP list       # pop from head/tail
LRANGE list 0 -1       # all elements
BLPOP list timeout     # blocking pop (consumer pattern)
LLEN list
LTRIM list start end   # keep only this range

# SET — unique membership
SADD set val1 val2
SISMEMBER set val
SMEMBERS set
SCARD set              # count
SINTER s1 s2           # intersection
SUNION s1 s2           # union
SDIFF s1 s2            # difference
SPOP set               # remove and return random member

# SORTED SET — leaderboards, priority queues
ZADD zset score member
ZSCORE zset member
ZRANK zset member      # rank (lowest score = 0)
ZREVRANK zset member   # rank from highest
ZRANGE zset 0 -1 WITHSCORES     # all, low to high
ZREVRANGE zset 0 9 WITHSCORES   # top 10 high to low
ZINCRBY zset delta member
ZRANGEBYSCORE zset min max
ZCARD zset / ZCOUNT zset min max
ZREMRANGEBYRANK zset 0 -101     # keep top 100

# Pub/Sub
PUBLISH channel message
SUBSCRIBE channel
PSUBSCRIBE pattern*

# Transactions
MULTI / EXEC / DISCARD

# Scripting (atomic)
EVAL "return redis.call('get', KEYS[1])" 1 mykey
```

### Caching Patterns

| Pattern | Flow | Best For |
|---------|------|---------|
| **Cache-Aside** | Read cache → miss → read DB → write cache | Read-heavy, cache misses OK |
| **Write-Through** | Write DB + write cache simultaneously | Always fresh cache |
| **Write-Behind** | Write cache → async write DB | Lowest write latency |
| **Read-Through** | Cache fetches from DB on miss transparently | Simplified app code |

### Eviction Policies (maxmemory-policy)

| Policy | Behavior |
|--------|----------|
| `noeviction` | Error on new writes |
| `allkeys-lru` | LRU any key ← **recommended for general cache** |
| `volatile-lru` | LRU among TTL keys only |
| `allkeys-lfu` | LFU any key (frequency-based) |
| `volatile-ttl` | Evict closest-to-expiry first |
| `allkeys-random` | Random any key |

### Key Design Patterns

```bash
# Naming: type:id:attribute
user:1:profile
session:abc123
cache:product:42
rate:user:123
leaderboard:weekly
queue:email:outbound

# Rate limiting (fixed window)
INCR rate:user:123
EXPIRE rate:user:123 60   # 60-second window

# Distributed lock
SET lock:resource nx ex 30   # acquire (NX=only if not exists, EX=30s TTL)
DEL lock:resource            # release (with Lua check in production)

# Job queue (SKIP LOCKED analog)
RPUSH queue:jobs job_payload
BLPOP queue:jobs 30         # consumer blocks until job available
```

---

## CAP / Trade-off Quick Reference

| Database | Type | CAP | Best For |
|----------|------|-----|---------|
| PostgreSQL | Relational | CA* | OLTP, analytics, strong consistency |
| MySQL | Relational | CA* | Web apps, mixed workloads |
| MongoDB | Document | CP (tunable) | Flexible schema, hierarchical data |
| Cassandra | Wide-column | AP | High-write, time-series, geo-distributed |
| DynamoDB | Key-value | AP (tunable) | Serverless, auto-scaling, AWS native |
| Redis | Key-value | CP | Cache, sessions, pub/sub, leaderboards |
| Neo4j | Graph | CA* | Social graphs, fraud, recommendations |
| HBase | Wide-column | CP | Large-scale Hadoop ecosystem |
| Elasticsearch | Document | AP | Full-text search, log analytics |

*CA in single-node context; must choose CP or AP when distributed

---

## Choosing the Right Database

```
Relational data + ACID + complex queries  → PostgreSQL / MySQL
Flexible schema + hierarchical            → MongoDB
High-write + time-series + eventual OK    → Cassandra / DynamoDB
Sub-millisecond + cache + sessions        → Redis
Full-text + search + ranking              → Elasticsearch
Graph + relationships + traversal         → Neo4j
Analytics + petabyte + BI tools           → BigQuery / Snowflake / Redshift
Semantic / similarity / embedding search  → pgvector / Qdrant / Pinecone
```

---

## Vector Database Quick Reference

### Distance Operators (pgvector)

| Operator | Metric | Best For |
|----------|--------|----------|
| `<->` | L2 / Euclidean | Image embeddings, spatial |
| `<=>` | Cosine distance | Text, NLP (direction only) |
| `<#>` | Negative dot product | Score-based, normalized vecs |

```sql
-- Cosine similarity search (1 - cosine_distance)
SELECT id, content,
       1 - (embedding <=> '[0.1,0.2,...]'::vector) AS similarity
FROM documents
ORDER BY embedding <=> '[0.1,0.2,...]'::vector
LIMIT 5;

-- Hybrid: vector search + metadata filter
SELECT id, content
FROM documents
WHERE source = 'wikipedia'        -- pre-filter
ORDER BY embedding <=> query_vec
LIMIT 10;
```

### pgvector Index Types

```sql
-- HNSW (recommended — fast queries, higher memory)
CREATE INDEX ON documents USING hnsw (embedding vector_cosine_ops)
WITH (m = 16, ef_construction = 64);

-- IVF-Flat (lower memory, needs training data)
CREATE INDEX ON documents USING ivfflat (embedding vector_l2_ops)
WITH (lists = 100);  -- lists ≈ sqrt(row_count)

-- Tune recall at query time (session-level)
SET hnsw.ef_search = 100;   -- default 40; higher = better recall
```

### ANN Algorithm Comparison

| Algorithm | Query Speed | Recall | Memory | Updates | Sweet Spot |
|-----------|------------|--------|--------|---------|-----------|
| Brute Force | O(n×d) | 100% | Low | Always | < 100K rows |
| **HNSW** | O(log n) | ~95% | High | Limited | < 100M rows |
| IVF-Flat | Fast | ~90% | Medium | Rebuild | 1M–100M rows |
| IVF-PQ | Very fast | ~85% | Very low | Rebuild | 100M+ rows |
| ANNOY | Fast | ~85% | Low | No | Read-only |

### Similarity Metrics

| Metric | Formula | Notes |
|--------|---------|-------|
| Cosine | `(A·B)/(‖A‖‖B‖)` | Most common for text; magnitude-invariant |
| Dot Product | `Σ(aᵢ×bᵢ)` | = cosine when vectors are unit-normalized |
| L2 Euclidean | `√Σ(aᵢ-bᵢ)²` | Good for image embeddings |

**Tip:** Normalize all vectors to unit length at insert time → dot product = cosine (faster, no division)

### Vector DB Feature Comparison

| | pgvector | Qdrant | Pinecone | Weaviate | Chroma |
|--|---------|--------|---------|---------|-------|
| SQL joins | ✅ | ❌ | ❌ | GraphQL | ❌ |
| Hybrid search | Manual | ✅ | ❌ | ✅ BM25 | ❌ |
| Self-hosted | ✅ | ✅ | ❌ | ✅ | ✅ |
| Scale | <5M | 100M+ | Unlimited | 100M+ | <1M |
| Best for | Existing PG | Production RAG | Managed cloud | Hybrid search | Prototyping |

### RAG Schema Pattern (pgvector)

```sql
CREATE TABLE chunks (
    chunk_id        BIGSERIAL PRIMARY KEY,
    document_id     INT NOT NULL,
    chunk_index     INT NOT NULL,
    content         TEXT NOT NULL,
    token_count     INT NOT NULL,
    embedding       vector(1536),            -- match model output dims
    embedding_model VARCHAR(100) NOT NULL,   -- track for migration!
    metadata        JSONB DEFAULT '{}',
    created_at      TIMESTAMP DEFAULT NOW(),
    UNIQUE (document_id, chunk_index)
);
CREATE INDEX ON chunks USING hnsw (embedding vector_cosine_ops);
CREATE INDEX ON chunks USING GIN(metadata);  -- filter on metadata fields
```

### HNSW Key Parameters

| Parameter | Default | Effect |
|-----------|---------|--------|
| `m` | 16 | Connections per node — higher = better recall, more memory |
| `ef_construction` | 64 | Build-time search width — higher = better index quality |
| `ef_search` | 40 | Query-time search width — tune per query for recall vs speed |

**Rule of thumb:** `ef_search` ≥ `top_k`; doubling `ef_search` improves recall ~2–5% at ~2× latency cost

### Decision Framework

```
Already on PostgreSQL AND < 5M vectors?
  → pgvector (zero additional infrastructure)

Need rich payload filtering + production scale?
  → Qdrant (self-hosted) or Weaviate

Zero infra ops, fastest path to prod?
  → Pinecone

Need BM25 keyword + vector hybrid search built-in?
  → Weaviate or Qdrant (sparse vectors)

Local dev / LangChain prototype?
  → Chroma

Billions of vectors, own infra, research control?
  → FAISS (IVF-PQ)
```

### Common Interview Q&A (One-liners)

| Question | Answer |
|----------|--------|
| Why not B-Tree for vectors? | Curse of dimensionality — equidistant points above ~20 dims |
| HNSW vs IVF-Flat? | HNSW: faster queries, more memory; IVF: lower memory, slower |
| What is product quantization? | Compresses vectors into cluster IDs — 16×–64× smaller, slightly lower recall |
| Cosine vs dot product? | Equivalent when vectors are unit-normalized (L2 norm = 1) |
| How to migrate embedding models? | Store model name per row; dual-write during migration; re-embed in parallel |
| What is hybrid search? | Vector similarity + BM25 keyword, combined via RRF or linear blend |
| Pre-filter vs post-filter? | Pre-filter: accurate but may return < K; post-filter: over-fetch then trim |
