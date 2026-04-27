# Project 02 — E-Commerce Database

> **Level:** Intermediate | **Tech:** PostgreSQL | **Focus:** Complex joins, window functions, reporting, optimization

---

## Project Overview

A production-style e-commerce database covering the full order lifecycle from product catalog to fulfillment. This is the most interview-relevant project — nearly every data engineer / data analyst SQL interview uses an e-commerce schema.

**Portfolio value:** Demonstrates ability to handle complex multi-table schemas, write revenue reporting queries, use window functions for business metrics, and optimize slow queries.

---

## Schema

```
customers ──< orders ──< order_items >── products >── categories
                │
                ▼
            shipments
```

→ Full schema: [schema.sql](./schema.sql)  
→ Sample data: [seed.sql](./seed.sql)  
→ Queries: [queries.sql](./queries.sql)

---

## Key Interview Queries Included

1. **Month-over-month revenue growth** with LAG()
2. **Customer lifetime value (CLV)** — total spent per customer + rank
3. **Product repurchase rate** — % of buyers who bought again
4. **Cohort retention** — % of customers from month X active in month X+N
5. **RFM segmentation** — Recency, Frequency, Monetary scoring
6. **Cart abandonment** (orders created but no items)
7. **Top products per category** with DENSE_RANK
8. **Revenue by geography** with ROLLUP
9. **Average order value trend**
10. **Funnel analysis** — orders by status

---

## Setup

```bash
psql -h localhost -U postgres -c "CREATE DATABASE ecommerce_db;"
psql -h localhost -U postgres -d ecommerce_db -f schema.sql
psql -h localhost -U postgres -d ecommerce_db -f seed.sql
```
