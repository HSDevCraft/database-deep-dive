# Project 01 — Library Management System

> **Level:** Beginner | **Tech:** PostgreSQL | **Focus:** Schema design, CRUD, reporting queries

---

## Project Overview

A complete relational database for a public library. Covers book catalog management, member registration, copy tracking, and loan management.

**Portfolio value:** Demonstrates clean schema design, proper use of constraints, and the ability to write business-logic queries (overdue books, most-borrowed books, member history).

---

## Business Requirements

1. Track books with multiple authors (M:N)
2. Each book can have multiple physical copies with condition tracking
3. Members can borrow copies; each loan has a due date and return date
4. Track overdue loans and calculate fines
5. Support reporting: popular books, active members, overdue count

---

## Entity Relationship Diagram

```
┌─────────────┐     ┌──────────────────┐     ┌─────────────┐
│   authors   │────<│   book_authors   │>────│    books    │
├─────────────┤     └──────────────────┘     ├─────────────┤
│ author_id   │                              │ book_id     │
│ name        │                              │ isbn        │
│ nationality │                              │ title       │
│ birth_year  │                              │ genre       │
└─────────────┘                              │ pub_year    │
                                             └──────┬──────┘
                                                    │ 1
                                                    │
                                                    ▼ N
                                             ┌──────────────┐
                                             │    copies    │
                                             ├──────────────┤
                                             │ copy_id      │
                                             │ book_id (FK) │
                                             │ condition    │
                                             │ acquired_on  │
                                             └──────┬───────┘
                                                    │ 1
                                                    │
                                                    ▼ N
┌─────────────┐                             ┌──────────────┐
│   members   │────────────────────────────>│    loans     │
├─────────────┤                             ├──────────────┤
│ member_id   │                             │ loan_id      │
│ name        │                             │ copy_id (FK) │
│ email       │                             │ member_id(FK)│
│ phone       │                             │ loan_date    │
│ joined_date │                             │ due_date     │
│ status      │                             │ return_date  │
└─────────────┘                             │ fine_amount  │
                                            └──────────────┘
```

---

## Schema

```sql
-- See schema.sql for the complete DDL
```

→ Full schema: [schema.sql](./schema.sql)  
→ Sample data: [seed.sql](./seed.sql)  
→ Queries: [queries.sql](./queries.sql)

---

## Key Interview Queries

### 1. Books currently on loan (overdue first)
```sql
SELECT
    b.title,
    m.name AS borrower,
    l.due_date,
    CURRENT_DATE - l.due_date AS days_overdue
FROM loans l
JOIN copies c ON l.copy_id = c.copy_id
JOIN books b ON c.book_id = b.book_id
JOIN members m ON l.member_id = m.member_id
WHERE l.return_date IS NULL
ORDER BY days_overdue DESC;
```

### 2. Most borrowed books (all time)
```sql
SELECT b.title, COUNT(l.loan_id) AS times_borrowed
FROM loans l
JOIN copies c ON l.copy_id = c.copy_id
JOIN books b ON c.book_id = b.book_id
GROUP BY b.book_id, b.title
ORDER BY times_borrowed DESC
LIMIT 10;
```

### 3. Members with outstanding fines
```sql
SELECT m.name, m.email, SUM(l.fine_amount) AS total_fines
FROM members m
JOIN loans l ON m.member_id = l.member_id
WHERE l.fine_amount > 0 AND l.return_date IS NULL
GROUP BY m.member_id, m.name, m.email
ORDER BY total_fines DESC;
```

---

## Setup

```bash
# 1. Start PostgreSQL
docker run -d --name pg-interview -e POSTGRES_PASSWORD=postgres -p 5432:5432 postgres:16

# 2. Create database and load schema
psql -h localhost -U postgres -c "CREATE DATABASE library_db;"
psql -h localhost -U postgres -d library_db -f schema.sql
psql -h localhost -U postgres -d library_db -f seed.sql

# 3. Run queries
psql -h localhost -U postgres -d library_db -f queries.sql
```
