# System Design Module 02 — Normalization

> Eliminate redundancy and anomalies. Know when to normalize and when to deliberately break the rules.

---

## Learning Objectives

- Identify and fix 1NF, 2NF, 3NF, and BCNF violations
- Understand what anomalies normalization prevents
- Make a principled case for denormalization when performance demands it
- Apply these concepts to real schema design decisions

---

## 🎯 Interviewer Lens

Normalization tests your understanding of **data integrity**. Interviewers listen for:
1. Can you spot anomalies in a denormalized table?
2. Can you systematically normalize to 3NF?
3. Do you know when 3NF is wrong and denormalization is correct?
4. Can you reason about trade-offs without dogma?

---

## Why Normalization?

An unnormalized table suffers from three anomalies:

| Anomaly | Description | Example |
|---------|-------------|---------|
| **Insert anomaly** | Can't add data without adding other data | Can't add a course until a student enrolls |
| **Update anomaly** | Changing one fact requires updating multiple rows | Moving a department changes N employee rows |
| **Delete anomaly** | Deleting one entity accidentally deletes another | Deleting the last student in a course loses the course |

---

## Starting Point — The Unnormalized Table

```sql
-- This single table captures orders. It has all anomalies.
CREATE TABLE order_records_unnormalized (
    order_id        INT,
    customer_id     INT,
    customer_name   VARCHAR(100),   -- depends only on customer_id (not order)
    customer_email  VARCHAR(100),   -- depends only on customer_id
    customer_city   VARCHAR(50),    -- depends only on customer_id
    product_id      INT,
    product_name    VARCHAR(100),   -- depends only on product_id
    category        VARCHAR(50),    -- depends only on product_id
    category_dept   VARCHAR(50),    -- depends on category (transitive)
    quantity        INT,
    unit_price      NUMERIC(10,2),
    order_date      DATE,
    sales_rep       VARCHAR(100),   -- depends only on... what?
    sales_rep_region VARCHAR(50)    -- depends on sales_rep (transitive)
);
```

---

## First Normal Form (1NF)

**Rule:** Every column must contain atomic (indivisible) values. No repeating groups.

### Violation: Non-atomic values

```sql
-- VIOLATES 1NF: multiple values in one column
| order_id | products                           | quantities  |
|----------|------------------------------------|-------------|
| 1        | "Laptop, Mouse, Keyboard"          | "1, 2, 1"  |
| 2        | "Monitor"                          | "1"         |

-- VIOLATES 1NF: repeating group columns
| order_id | product1 | qty1 | product2 | qty2 | product3 | qty3 |
|----------|----------|------|----------|------|----------|------|
| 1        | Laptop   | 1    | Mouse    | 2    | Keyboard | 1    |
```

### Fix: Separate into rows

```sql
-- SATISFIES 1NF: one value per cell, one fact per row
| order_id | product_id | quantity |
|----------|------------|----------|
| 1        | P001       | 1        |
| 1        | P002       | 2        |
| 1        | P003       | 1        |
| 2        | P004       | 1        |
```

**1NF also requires:** a primary key exists (no duplicate rows).

---

## Second Normal Form (2NF)

**Rule:** Must be in 1NF. Every non-key attribute must depend on the **whole** primary key, not just part of it. (Only relevant when PK is composite.)

### Violation: Partial dependency

```sql
-- PK is (order_id, product_id) — composite
| order_id | product_id | product_name | category | quantity | unit_price |
|----------|------------|--------------|----------|----------|------------|

-- product_name and category depend ONLY on product_id (partial dependency!)
-- quantity and unit_price depend on the full (order_id, product_id) ✓
```

### Fix: Decompose into separate tables

```sql
-- Products table: product attributes depend only on product_id
CREATE TABLE products (
    product_id   INT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    category     VARCHAR(50)
);

-- Order items: only full-PK dependent attributes remain
CREATE TABLE order_items (
    order_id    INT,
    product_id  INT REFERENCES products(product_id),
    quantity    INT,
    unit_price  NUMERIC(10,2),
    PRIMARY KEY (order_id, product_id)
);
```

---

## Third Normal Form (3NF)

**Rule:** Must be in 2NF. No non-key attribute depends on another non-key attribute (no transitive dependencies).

### Violation: Transitive dependency

```sql
-- In the orders table:
-- order_id → sales_rep_id → sales_rep_region
-- sales_rep_region transitively depends on order_id through sales_rep_id
-- (It doesn't directly depend on order_id, it depends on sales_rep_id)

| order_id | customer_id | sales_rep_id | sales_rep_name | sales_rep_region |
|----------|-------------|--------------|----------------|------------------|

-- Similarly:
-- order_id → customer_id → customer_city
-- customer_city is a transitive dependency via customer_id
```

### Fix: Move transitively dependent attributes to their own table

```sql
-- Customers table
CREATE TABLE customers (
    customer_id   INT PRIMARY KEY,
    customer_name VARCHAR(100),
    customer_email VARCHAR(100) UNIQUE,
    customer_city VARCHAR(50)   -- moved here; depends on customer_id
);

-- Sales reps table
CREATE TABLE sales_reps (
    sales_rep_id   INT PRIMARY KEY,
    rep_name       VARCHAR(100),
    region         VARCHAR(50)   -- moved here; depends on sales_rep_id
);

-- Orders table (3NF clean)
CREATE TABLE orders (
    order_id     INT PRIMARY KEY,
    customer_id  INT REFERENCES customers(customer_id),
    sales_rep_id INT REFERENCES sales_reps(sales_rep_id),
    order_date   DATE
);
```

---

## Boyce-Codd Normal Form (BCNF)

**Rule:** Must be in 3NF. For every functional dependency X → Y, X must be a superkey (can uniquely identify any row).

BCNF handles edge cases 3NF misses when there are multiple overlapping candidate keys.

### Violation example

```sql
-- Course scheduling: (student, course) → professor, (professor, course) → classroom
-- student_id, course_id → professor_id  (student + course determines professor)
-- professor_id, course_id → classroom   (professor + course determines classroom)

| student_id | course_id | professor_id | classroom |
-- professor_id is not a superkey, yet professor_id → classroom is a dependency
-- This violates BCNF
```

### Fix: Further decompose

```sql
CREATE TABLE course_professor (professor_id INT, course_id INT, classroom VARCHAR(20), PRIMARY KEY (professor_id, course_id));
CREATE TABLE student_enrollment (student_id INT, course_id INT, professor_id INT, PRIMARY KEY (student_id, course_id));
```

---

## Normalization Summary

```
Original Table (UNF)
     │
     │  Atomic values, no repeating groups
     ▼
   1NF  ──────────────────── Eliminates: multi-valued cells, repeating groups
     │
     │  Remove partial dependencies (on part of composite PK)
     ▼
   2NF  ──────────────────── Eliminates: insert/update/delete anomalies on partial deps
     │
     │  Remove transitive dependencies (non-key → non-key)
     ▼
   3NF  ──────────────────── Eliminates: transitive dependency anomalies
     │
     │  Every determinant is a superkey
     ▼
  BCNF  ──────────────────── Eliminates: remaining anomalies from overlapping candidate keys
```

**In practice:** 3NF is the standard production target. BCNF is rarely needed but good to know for interviews.

---

## When to Denormalize

Normalization is correct for OLTP. But sometimes you should deliberately break it:

### Reason 1: Read performance

```sql
-- Instead of joining orders + order_items + products on every dashboard load,
-- store a denormalized summary:
CREATE TABLE order_summary (
    order_id       INT PRIMARY KEY,
    customer_name  VARCHAR(100),  -- denormalized from customers
    item_count     INT,           -- precomputed
    total_amount   NUMERIC(10,2), -- precomputed
    top_category   VARCHAR(50)    -- precomputed
);
-- Populated by a nightly ETL or event-driven trigger
```

### Reason 2: Analytics / Data Warehousing (Star Schema)

```sql
-- Fact table (denormalized for analytical query speed)
CREATE TABLE fact_sales (
    sale_id       INT PRIMARY KEY,
    date_key      INT REFERENCES dim_date(date_key),
    product_key   INT REFERENCES dim_product(product_key),
    customer_key  INT REFERENCES dim_customer(customer_key),
    quantity      INT,
    revenue       NUMERIC(12,2),
    cost          NUMERIC(12,2),
    profit        NUMERIC(12,2)   -- denormalized: revenue - cost
);

-- Dimension tables (small, denormalized for BI query convenience)
CREATE TABLE dim_product (
    product_key   INT PRIMARY KEY,
    product_name  VARCHAR(100),
    category      VARCHAR(50),    -- denormalized
    subcategory   VARCHAR(50),    -- denormalized
    brand         VARCHAR(50),    -- denormalized
    supplier_name VARCHAR(100)    -- denormalized from suppliers
);
```

### Reason 3: High-traffic hot paths

```sql
-- User profile read 10,000 times/sec — avoid JOIN every time
CREATE TABLE user_profiles (
    user_id          INT PRIMARY KEY,
    username         VARCHAR(50),
    avatar_url       TEXT,
    follower_count   INT,   -- denormalized counter (updated by trigger/event)
    following_count  INT,   -- denormalized counter
    post_count       INT    -- denormalized counter
);
```

---

## Denormalization Trade-offs

| Benefit | Risk |
|---------|------|
| Faster reads (no joins) | Data redundancy |
| Simpler queries | Update anomalies (must keep copies in sync) |
| Better BI query performance | Larger storage footprint |
| Reduced join cost on hot paths | More complex write logic |

**Golden rule:** Normalize first, then denormalize specific bottlenecks with measurement data.

---

## Interview Insights

- **Walk through the NF steps** — don't just state the answer; identify the dependency violations explicitly
- **Know the dependency terminology:** functional dependency (X → Y), partial dependency, transitive dependency, candidate key, superkey
- **"When would you denormalize?"** — answer with specific scenarios (analytics, caching, high-read hot paths), not "when joins are slow"
- **Star schema = intentional denormalization** for OLAP — mention this to show awareness of the analytics world
- **3NF is the practical target** for OLTP; perfect BCNF is often too many tables in practice
