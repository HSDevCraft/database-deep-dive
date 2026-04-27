# Problem 003 — Running Total with Reset on Condition

**Difficulty:** Medium
**Tags:** `window-functions` `cumulative-sum` `conditional-logic`
**Source:** Stripe / Shopify / Finance Companies

---

## Problem Statement

Given a `transactions` table, calculate a running balance per account. The balance should reset to 0 whenever the cumulative sum drops below zero (overdraft protection simulation). Return account_id, transaction_date, amount, and the protected running balance.

### Schema

```sql
CREATE TABLE transactions (
    txn_id      SERIAL PRIMARY KEY,
    account_id  INT NOT NULL,
    txn_date    DATE NOT NULL,
    amount      NUMERIC(10,2) NOT NULL  -- positive=credit, negative=debit
);
```

### Sample Data

| txn_id | account_id | txn_date | amount |
|--------|-----------|---------|--------|
| 1 | 1 | 2024-01-01 | 1000.00 |
| 2 | 1 | 2024-01-05 | -400.00 |
| 3 | 1 | 2024-01-10 | -800.00 |
| 4 | 1 | 2024-01-15 | 500.00 |
| 5 | 1 | 2024-01-20 | -100.00 |

### Expected Output (running_balance with reset at 0)

| account_id | txn_date | amount | standard_balance | protected_balance |
|-----------|---------|--------|-----------------|------------------|
| 1 | 2024-01-01 | 1000 | 1000 | 1000 |
| 1 | 2024-01-05 | -400 | 600 | 600 |
| 1 | 2024-01-10 | -800 | -200 | 0 ← reset! |
| 1 | 2024-01-15 | 500 | 300 | 500 ← starts fresh |
| 1 | 2024-01-20 | -100 | 200 | 400 |

---

## Approach 1 — Standard Running Total (No Reset)

```sql
SELECT
    account_id,
    txn_date,
    amount,
    SUM(amount) OVER (
        PARTITION BY account_id
        ORDER BY txn_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_balance
FROM transactions
ORDER BY account_id, txn_date;
```

---

## Approach 2 — Running Total with Floor at 0 (Simple GREATEST)

For the simpler version where each row just takes the MAX(running_total, 0):

```sql
SELECT
    account_id,
    txn_date,
    amount,
    GREATEST(0,
        SUM(amount) OVER (
            PARTITION BY account_id
            ORDER BY txn_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )
    ) AS protected_balance
FROM transactions
ORDER BY account_id, txn_date;
```

**Note:** This floors each row independently. The true "reset and restart" behavior (row 5 showing 400 instead of 200) requires a recursive approach.

---

## Approach 3 — True Reset (Recursive CTE)

For the exact "reset to 0 and start fresh" semantics:

```sql
WITH RECURSIVE balanced AS (
    -- Anchor: first transaction per account
    SELECT
        txn_id,
        account_id,
        txn_date,
        amount,
        GREATEST(amount, 0) AS running_balance  -- can't start below 0
    FROM (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY txn_date) AS rn
        FROM transactions
    ) t WHERE rn = 1

    UNION ALL

    SELECT
        t.txn_id,
        t.account_id,
        t.txn_date,
        t.amount,
        GREATEST(b.running_balance + t.amount, 0) AS running_balance  -- floor at 0
    FROM transactions t
    JOIN balanced b ON t.account_id = b.account_id
                   AND t.txn_date > b.txn_date
                   AND NOT EXISTS (
                       SELECT 1 FROM transactions t2
                       WHERE t2.account_id = t.account_id
                         AND t2.txn_date > b.txn_date
                         AND t2.txn_date < t.txn_date
                   )
)
SELECT account_id, txn_date, amount, running_balance
FROM balanced
ORDER BY account_id, txn_date;
```

---

## Interview Insights

- **Most interviewers accept Approach 2** (GREATEST + window) for the "floor at 0" requirement — ask for clarification on whether "reset" means floor or restart
- **Approach 3** shows deep understanding of recursive CTEs for state-dependent calculations  
- **The distinction matters in finance:** floor-at-0 (visual) vs true-reset (behavioral — e.g., the next credit adds to 0 not the negative balance)
- **Follow-up:** "Now calculate the number of times the balance dropped to 0 (overdraft count) per account" → `COUNT(*) FILTER (WHERE running_balance = 0 AND amount < 0)`
