# Project 03 — Analytics Dashboard Database

> **Level:** Intermediate-Advanced | **Tech:** PostgreSQL | **Focus:** Time-series, aggregations, materialized views, reporting

---

## Project Overview

A SaaS analytics platform backend — tracking user events, product metrics, and business KPIs. This project focuses on the patterns used in data engineering and analytics roles.

**Portfolio value:** Shows proficiency with time-series data, efficient aggregation via materialized views, funnel analysis, and metric trend queries — common in data analyst and data engineer interviews.

---

## Schema

```
events ──< event_properties
  │
  └──> users ──> accounts (tenants)

daily_metrics (pre-aggregated)
funnel_steps
```

→ Full schema + seed + queries: see files in this directory.

---

## Key Patterns Demonstrated

1. **Event tracking schema** — flexible `event_type` + JSONB properties
2. **Daily rollup materialized view** — pre-aggregate counts for dashboard speed
3. **Funnel analysis** — conversion rates between ordered steps
4. **DAU / WAU / MAU** — daily/weekly/monthly active users
5. **Retention cohorts** — day-N retention after signup
6. **Feature adoption** — which features are used most
7. **Time-series gap filling** — show 0 on days with no events

---

## Schema

```sql
-- See schema.sql for full DDL
```

→ [schema.sql](./schema.sql)  
→ [seed.sql](./seed.sql)  
→ [queries.sql](./queries.sql)

---

## Setup

```bash
psql -h localhost -U postgres -c "CREATE DATABASE analytics_db;"
psql -h localhost -U postgres -d analytics_db -f schema.sql
psql -h localhost -U postgres -d analytics_db -f seed.sql
psql -h localhost -U postgres -d analytics_db -f queries.sql
```
