# Transactions and Concurrency

> ACID properties, isolation levels, locking, and deadlocks — a complete reference.

---

## 1. ACID Properties

Every database transaction must satisfy ACID to be reliable:

### Atomicity — All or Nothing

A transaction is an indivisible unit. Either ALL operations commit, or NONE do.

```sql
-- Atomic bank transfer: both UPDATE or neither
BEGIN;
UPDATE accounts SET balance = balance - 500 WHERE id = 'A';  -- debit
UPDATE accounts SET balance = balance + 500 WHERE id = 'B';  -- credit
COMMIT;   -- both apply
-- If the second UPDATE fails: ROLLBACK → neither applies
```

**Implementation:** Write-Ahead Logging (WAL). Changes are written to a log before the actual table; if the process dies mid-transaction, the log is replayed or rolled back on restart.

### Consistency — Valid State to Valid State

A transaction takes the database from one valid state to another. All constraints (FK, UNIQUE, CHECK, NOT NULL) must hold after the transaction.

```sql
-- If this violates a CHECK constraint, PostgreSQL rolls back automatically
BEGIN;
UPDATE employees SET salary = -5000 WHERE id = 1;  -- violates CHECK salary > 0
-- PostgreSQL: ERROR: new row violates check constraint → transaction aborted
ROLLBACK;
```

### Isolation — Transactions Don't Interfere

Concurrent transactions behave as if they ran serially. The *degree* of isolation is configurable (see isolation levels below).

### Durability — Committed Data Survives Crashes

Once COMMIT is acknowledged, the data is persisted even if the server crashes immediately after.

**Implementation:** WAL ensures committed transactions are written to durable storage before COMMIT returns.

---

## 2. Read Phenomena — What Bad Isolation Causes

| Phenomenon | Description |
|-----------|-------------|
| **Dirty Read** | Transaction reads data another transaction hasn't committed yet (may be rolled back) |
| **Non-repeatable Read** | Re-reading the same row gives different values (another transaction committed a change in between) |
| **Phantom Read** | Re-executing a range query returns different rows (another transaction inserted/deleted rows) |
| **Serialization Anomaly** | Result differs from any serial execution order (write skew, lost update) |

```
Dirty Read:
  T1 writes row X (uncommitted)
  T2 reads row X → sees T1's uncommitted value
  T1 rolls back → T2's read was "dirty" (wrong)

Non-repeatable Read:
  T1 reads row X → value = 100
  T2 updates row X → value = 200, commits
  T1 reads row X again → value = 200 (different!)

Phantom Read:
  T1: SELECT * FROM orders WHERE amount > 100 → returns 3 rows
  T2: INSERT INTO orders (amount) VALUES (500), commits
  T1: SELECT * FROM orders WHERE amount > 100 → returns 4 rows (phantom!)
```

---

## 3. Isolation Levels

```
                 Dirty   Non-repeatable  Phantom  Serialization
Level            Read    Read            Read     Anomaly
─────────────────────────────────────────────────────────────
READ UNCOMMITTED  ✗       ✗               ✗         ✗
READ COMMITTED    ✓       ✗               ✗         ✗
REPEATABLE READ   ✓       ✓               ✗(pg:✓)   ✗
SERIALIZABLE      ✓       ✓               ✓         ✓

✓ = protected   ✗ = may occur   (pg = PostgreSQL behavior)
```

### READ UNCOMMITTED — Almost Never Used

Allows dirty reads. PostgreSQL doesn't actually implement this — it falls back to READ COMMITTED.

### READ COMMITTED — Default in PostgreSQL

```sql
-- Default in PostgreSQL and Oracle
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- Each statement sees a fresh snapshot of committed data
-- Protects against: dirty reads
-- Does NOT protect against: non-repeatable reads, phantoms
```

**Real impact:** A long reporting query may see different rows inserted by concurrent transactions as it scans.

### REPEATABLE READ

```sql
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

-- Snapshot taken at transaction start
-- Re-reading a row always gives the same value
-- PostgreSQL: also prevents phantom reads (snapshot prevents seeing new rows)
-- MySQL InnoDB: prevents phantom reads via gap locks
```

**Use for:** Reports that must be internally consistent (e.g., a financial snapshot).

### SERIALIZABLE — Strictest

```sql
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

-- Transactions behave as if run one at a time
-- PostgreSQL uses Serializable Snapshot Isolation (SSI) — optimistic
-- Detects conflicts at commit time; one transaction may be rolled back
-- Protects against: all anomalies including write skew
```

**Use for:** Financial operations, inventory decrement, anything requiring absolute correctness.

---

## 4. Locks

### Shared Lock vs Exclusive Lock

```sql
-- Shared lock (S lock): multiple readers can hold simultaneously
-- Acquired automatically by SELECT in some isolation levels
SELECT * FROM accounts WHERE id = 1;          -- no explicit lock in READ COMMITTED

-- Shared lock: explicit (other readers OK, writers must wait)
SELECT * FROM accounts WHERE id = 1 FOR SHARE;

-- Exclusive lock (X lock): only one holder; blocks all others
-- Acquired automatically by UPDATE, DELETE, INSERT
UPDATE accounts SET balance = balance - 100 WHERE id = 1;

-- Explicit exclusive lock: prevent anyone from reading or writing
SELECT * FROM accounts WHERE id = 1 FOR UPDATE;
```

### Row-Level vs Table-Level Locks

```sql
-- Row-level lock: only locks specific rows (most specific)
SELECT * FROM inventory WHERE product_id = 42 FOR UPDATE;  -- locks row 42 only

-- Table-level lock: blocks all operations on the table (use sparingly)
LOCK TABLE inventory IN EXCLUSIVE MODE;

-- Advisory locks: application-level locks with custom IDs
SELECT pg_advisory_lock(12345);       -- acquire
SELECT pg_advisory_unlock(12345);     -- release
-- Useful for: preventing duplicate job execution
```

### Lock Types in PostgreSQL

| Lock | Abbr | Acquired By | Conflicts With |
|------|------|-------------|---------------|
| ACCESS SHARE | AS | SELECT | ACCESS EXCLUSIVE only |
| ROW SHARE | RS | SELECT FOR UPDATE/SHARE | ACCESS EXCLUSIVE, EXCLUSIVE |
| ROW EXCLUSIVE | RX | UPDATE, DELETE, INSERT | SHARE and stronger |
| SHARE UPDATE EXCLUSIVE | SUE | VACUUM, CREATE INDEX CONCURRENTLY | SUE and stronger |
| SHARE | S | CREATE INDEX | ROW EXCLUSIVE and stronger |
| SHARE ROW EXCLUSIVE | SRX | CREATE TRIGGER | SHARE and stronger |
| EXCLUSIVE | E | Rarely used directly | All except ACCESS SHARE |
| ACCESS EXCLUSIVE | AE | ALTER TABLE, DROP TABLE | Everything |

```sql
-- Check for lock waits
SELECT
    pid,
    pg_blocking_pids(pid) AS blocked_by,
    query,
    wait_event_type,
    wait_event
FROM pg_stat_activity
WHERE cardinality(pg_blocking_pids(pid)) > 0;
```

---

## 5. Deadlocks

A deadlock occurs when two transactions each hold a lock the other needs:

```
T1: LOCK row A → wants row B
T2: LOCK row B → wants row A
→ Neither can proceed → deadlock!
```

```sql
-- Deadlock scenario:
-- Transaction 1                    Transaction 2
BEGIN;                              BEGIN;
UPDATE accounts SET ...             UPDATE accounts SET ...
  WHERE id = 'A';  -- locks A        WHERE id = 'B';  -- locks B
                                    -- ... time passes ...
UPDATE accounts SET ...             UPDATE accounts SET ...
  WHERE id = 'B';  -- waits!          WHERE id = 'A';  -- DEADLOCK!
```

PostgreSQL automatically detects deadlocks and rolls back one transaction (the one with less work):
```
ERROR:  deadlock detected
DETAIL: Process 1234 waits for ShareLock on transaction 5678; blocked by process 5678.
        Process 5678 waits for ShareLock on transaction 1234; blocked by process 1234.
HINT:   See server log for query details.
```

### Preventing Deadlocks

```sql
-- Strategy 1: Always lock in the same order
-- BAD (causes deadlock between T1 and T2):
-- T1: lock A then B
-- T2: lock B then A

-- GOOD: always sort and lock in ascending ID order
WITH locks AS (
    SELECT * FROM accounts
    WHERE id IN ('A', 'B')
    ORDER BY id              -- consistent order!
    FOR UPDATE
)
UPDATE accounts SET balance = ... WHERE id IN (SELECT id FROM locks);

-- Strategy 2: Use SELECT FOR UPDATE NOWAIT (fail fast, don't wait)
SELECT * FROM accounts WHERE id = 'A' FOR UPDATE NOWAIT;
-- If lock not available immediately → ERROR (application retries)

-- Strategy 3: Use SELECT FOR UPDATE SKIP LOCKED (for job queues)
SELECT * FROM task_queue
WHERE status = 'pending'
ORDER BY created_at
FOR UPDATE SKIP LOCKED   -- skip rows locked by other workers
LIMIT 1;
-- This is the foundation of a PostgreSQL-based job queue!
```

---

## 6. Optimistic vs Pessimistic Locking

### Pessimistic Locking

```sql
-- Lock the row when you read it; hold until you commit
BEGIN;
SELECT * FROM products WHERE id = 42 FOR UPDATE;  -- lock immediately
-- ... application logic ...
UPDATE products SET stock = stock - 1 WHERE id = 42;
COMMIT;  -- lock released
```

**Use when:** High contention, conflicts are frequent, data must be exactly right.

### Optimistic Locking

```sql
-- No lock on read; check for concurrent modification before writing
ALTER TABLE products ADD COLUMN version INT DEFAULT 0;

-- Read without lock
SELECT id, stock, version FROM products WHERE id = 42;
-- Returns: stock=10, version=5

-- Update only if version hasn't changed
UPDATE products
SET stock = 9, version = 6
WHERE id = 42 AND version = 5;  -- version check!

-- If 0 rows updated → another transaction modified the row → RETRY
```

**Use when:** Low contention, conflicts are rare, read-heavy with occasional writes.

---

## 7. Two-Phase Locking (2PL)

The protocol underlying most lock-based isolation:

```
Growing phase:  Transaction acquires locks (cannot release any)
                │
                ▼ (lock point — maximum locks held)
                │
Shrinking phase: Transaction releases locks (cannot acquire new ones)

Strict 2PL: Hold all locks until commit/rollback (what PostgreSQL does)
```

---

## 8. MVCC — Multi-Version Concurrency Control

PostgreSQL uses MVCC so **readers never block writers** and **writers never block readers**:

```
Instead of locking a row when read:
  → Store MULTIPLE VERSIONS of each row (old version = visible to old transactions)
  → Each transaction sees a snapshot taken at its start
  → Writers create a NEW VERSION, don't overwrite in-place
  → Old versions are cleaned up by VACUUM

This is why:
  SELECT is fast (no lock needed)
  Long-running transactions can prevent VACUUM from cleaning old versions (table bloat!)
```

```sql
-- Check for long-running transactions causing table bloat
SELECT pid, age(clock_timestamp(), xact_start), query
FROM pg_stat_activity
WHERE xact_start IS NOT NULL
ORDER BY xact_start;

-- Regular VACUUM is critical
VACUUM ANALYZE employees;
```

---

## Interview Insights

- **"What's the difference between REPEATABLE READ and SERIALIZABLE?"** — SERIALIZABLE prevents write skew (interleaved transactions producing a result no serial order would); REPEATABLE READ does not
- **Deadlock prevention = consistent lock ordering** — this is the most practical answer
- **MVCC** is why PostgreSQL has high read concurrency — mention it to show depth
- **`SELECT FOR UPDATE SKIP LOCKED`** is the right way to build a job queue in PostgreSQL — shows production knowledge
- **`FOR UPDATE NOWAIT`** is for fail-fast scenarios where you'd rather retry than queue up
- **Optimistic locking with version column** is a common application pattern — most ORMs support it natively
