# System Design Module 03 — CAP Theorem

> The theoretical foundation behind every distributed database trade-off discussion.

---

## Learning Objectives

- Explain CAP theorem accurately without oversimplifying
- Classify real databases by their CAP behavior
- Discuss PACELC as a more nuanced extension
- Apply CAP reasoning to system design decisions

---

## 🎯 Interviewer Lens

CAP theorem is a senior system design question. Interviewers test:
1. **Accuracy:** Do you know what "partition" actually means?
2. **Real-world application:** Can you classify real databases?
3. **Nuance:** Do you know about PACELC and that the choice is more subtle than CA/CP/AP?
4. **Decision-making:** Given a scenario, can you justify the right CAP trade-off?

---

## 1. CAP Theorem Defined

**CAP Theorem (Brewer, 2000):** In a distributed data store, you can guarantee at most TWO of the three properties simultaneously during a network partition:

```
           Consistency (C)
               ▲
              / \
             /   \
            /     \
           /  ???  \
          /         \
         /           \
Availability (A)─────Partition Tolerance (P)
```

### The Three Properties

**Consistency (C):**
> Every read receives the most recent write or an error. All nodes see the same data at the same time.

```
Write "x=5" to node A
Read "x" from node B → must return 5 (not stale value)
```

**Availability (A):**
> Every request receives a (non-error) response, even if it might not contain the most recent data.

```
Node B is disconnected? → Still returns a response (possibly stale)
```

**Partition Tolerance (P):**
> The system continues to operate even when network messages between nodes are lost or delayed.

```
Network split: nodes A and B can't communicate → system still works
```

---

## 2. Why "CA" Doesn't Exist in Distributed Systems

The crucial insight: **in a distributed system, partition tolerance is not optional** — network failures happen in production. The real choice is:

```
Given that a partition WILL happen, do you choose:
  CP → Stay consistent, sacrifice availability (return errors during partition)
  AP → Stay available, sacrifice consistency (return potentially stale data)
```

**"CA" systems** (like single-node PostgreSQL) only exist because they don't distribute — they avoid partitions by having one node. The moment you go distributed, you must choose CP or AP.

---

## 3. How Real Systems Make the Choice

### CP Systems — Consistency over Availability

When a network partition occurs, CP systems refuse writes (or reads) rather than risk inconsistency.

| System | CP Behavior |
|--------|-------------|
| **HBase** | Will not serve reads/writes during region server failure |
| **Zookeeper** | Quorum required; won't respond if < half nodes available |
| **MongoDB (majority write concern)** | Primary election during partition; brief downtime |
| **Redis Cluster** | Slots not available during re-election |
| **Etcd** | Raft consensus; leader election takes seconds |

**Use CP when:**
- Financial transactions (must not double-charge or lose payments)
- Inventory management (must not oversell)
- Leader election / distributed locks

### AP Systems — Availability over Consistency

When a partition occurs, AP systems continue serving requests but may return stale data.

| System | AP Behavior |
|--------|-------------|
| **Cassandra** | Tunable; default is eventual consistency (AP) |
| **DynamoDB** | Eventual consistency by default; strongly consistent reads optional |
| **CouchDB** | Optimistic replication; conflicts resolved later |
| **Riak** | Always available; vector clocks for conflict resolution |

**Use AP when:**
- Social media feeds (1 second stale is fine)
- Product catalog views (slightly stale price is acceptable)
- Shopping cart (can reconcile at checkout)
- Analytics counters (approximate is fine)

### Tunable Consistency Systems

Many modern systems let you choose per-operation:

```python
# Cassandra: choose consistency level per query
session.execute("INSERT INTO ...", consistency_level=ConsistencyLevel.QUORUM)  # CP-like
session.execute("SELECT * FROM ...", consistency_level=ConsistencyLevel.ONE)   # AP-like

# DynamoDB: consistent reads
table.get_item(Key={"id": "1"}, ConsistentRead=True)   # CP-like
table.get_item(Key={"id": "1"}, ConsistentRead=False)  # AP-like (default)
```

---

## 4. PACELC — A Better Model

CAP only describes behavior during partitions. **PACELC** extends it to normal operation:

```
PACELC:
  If Partition (P): choose Availability (A) vs Consistency (C)
  ELse (E): choose Latency (L) vs Consistency (C)
```

**Why this matters:** Even without partitions, there's a trade-off between:
- **Low latency:** Return immediately from the nearest replica (may be stale)
- **Strong consistency:** Wait for all replicas to confirm (slower)

| System | During Partition | During Normal Op |
|--------|-----------------|------------------|
| DynamoDB | PA | EL (eventual, low latency) |
| Cassandra | PA | EL (tunable, default low latency) |
| MongoDB | PC | EC (strong consistency by default) |
| CRDT-based (Riak) | PA | EL |
| HBase | PC | EC |
| PostgreSQL | PC | EC |

---

## 5. Consistency Models (Spectrum)

```
STRONG ──────────────────────────────────────────── EVENTUAL

Linearizable → Sequential → Causal → Read-your-writes → Eventual

Linearizable:    Real-time ordering of all operations (most strict)
Sequential:      All nodes see same order, but not necessarily real-time
Causal:          Causally related writes appear in order
Read-your-writes: You always read your own writes (not others' necessarily)
Eventual:        All replicas will converge given no new updates (weakest)
```

### In Practice

```sql
-- PostgreSQL READ COMMITTED (default):
-- You read committed writes from others; never see uncommitted data
-- This is "read committed" isolation, a form of sequential consistency

-- PostgreSQL SERIALIZABLE:
-- Equivalent to linearizable (for a single node)
-- Transactions behave as if run serially, one at a time
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
```

---

## 6. Quorum-Based Systems

Many distributed systems use **quorum voting** to balance CP/AP:

```
For a cluster of N replicas:
W = write quorum (how many nodes must confirm a write)
R = read quorum (how many nodes must respond to a read)

Strong consistency: W + R > N  (read and write sets always overlap)
Availability:       W + R <= N (allow reads without write quorum)

Common setups:
N=3, W=2, R=2 → W+R=4 > 3 → strong consistency (CP)
N=3, W=1, R=1 → W+R=2 < 3 → high availability (AP)
N=5, W=3, R=3 → W+R=6 > 5 → CP with better fault tolerance (tolerates 2 failures)
```

---

## 7. Interview Decision Framework

**Scenario: "Design a payment processing system"**

```
→ Partition will occur (network is unreliable)
→ Must choose: CP or AP during partition
→ For payments: NEVER return stale data (double charge!)
→ Choose: CP — return error during partition rather than allow inconsistent payment
→ Use PostgreSQL with serializable transactions, or Spanner/CockroachDB for global
```

**Scenario: "Design a social media timeline"**

```
→ Partition will occur
→ Must choose: CP or AP
→ For timelines: slightly stale feed is acceptable; downtime is not
→ Choose: AP — show slightly stale timeline, never show "service unavailable"
→ Use Cassandra or DynamoDB with eventual consistency
```

**Scenario: "Design a product inventory system"**

```
→ Tricky! Need to prevent overselling (consistency) but also stay available
→ Consider: eventual consistency with compensation (optimistic)
  → Allow "pending" state, confirm availability at checkout
  → Use distributed lock (Redis SETNX) for the final decrement
  → Fallback: accept oversell → notify customer → apologize (some businesses accept this)
→ Or: CP for inventory writes (Redis with Lua script or PostgreSQL with SELECT FOR UPDATE)
```

---

## 8. Real Example: Bank Transfer

```sql
-- CP approach: strong consistency with isolation
BEGIN;
SELECT balance FROM accounts WHERE id = 'A' FOR UPDATE;  -- lock A
SELECT balance FROM accounts WHERE id = 'B' FOR UPDATE;  -- lock B
UPDATE accounts SET balance = balance - 100 WHERE id = 'A';
UPDATE accounts SET balance = balance + 100 WHERE id = 'B';
COMMIT;

-- If node goes down during this transaction: ROLLBACK (consistent, but unavailable)
-- AP approach: write to both optimistically, reconcile later (not appropriate for money)
```

---

## Interview Insights

- **Never say "CA"** for a distributed system — this signals a misconception; every distributed system must tolerate partitions
- **CAP is about partitions** — PACELC is about latency vs consistency during normal operation; mention both for depth
- **"Tunable consistency"** (Cassandra, DynamoDB) is the practical answer for most systems — don't need to pick a fixed position
- **Quorum math** (W+R>N) is impressive to mention — shows you understand the mechanism, not just the label
- **The right answer to "what CAP does your system use?"** is: "It depends on the operation type — financial transactions need CP, feed reads can be AP"
