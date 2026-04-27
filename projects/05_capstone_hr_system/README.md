# Project 05 — Capstone: HR & Payroll System

> **Level:** Advanced | **Tech:** PostgreSQL | **Focus:** Full design cycle, complex reporting, transactions, audit trail

---

## Project Overview

A complete HR and payroll system covering employee records, departments, job history, salary grades, benefits, leave management, and payroll runs. This is the capstone project that integrates everything learned across the course.

**Portfolio value:** The most complete and realistic schema in the course. Demonstrates schema design decisions (audit trail, soft delete, status machines, salary history), complex payroll calculations, and HR analytics — common in enterprise data engineering interviews.

---

## Schema Design Decisions (Explain in Interview)

1. **Salary history table** (not inline salary) — tracks every pay change with effective dates, enabling point-in-time queries
2. **Soft delete** on employees — `terminated_at` rather than deleting rows, preserving history
3. **Audit trail** (`created_by`, `updated_at`, `updated_by`) on sensitive tables
4. **Job history** — employees can change roles; full history preserved
5. **Status machine** on leave requests — `pending → approved/rejected`

---

## Schema Overview

```
departments ──< employees ──< salary_history
                    │──< job_history
                    │──< leave_requests
                    │──< payroll_entries
                    └──> manager (self-ref)

pay_grades
benefits ──< employee_benefits
```

→ [schema.sql](./schema.sql)  
→ [seed.sql](./seed.sql)  
→ [queries.sql](./queries.sql)

---

## Key Interview Queries Included

1. **Org chart traversal** — recursive CTE for full org hierarchy
2. **Point-in-time salary** — employee salary on a specific historical date
3. **Payroll calculation** — gross pay with deductions per employee
4. **Headcount trend** — employees added/left per month
5. **Salary band compliance** — employees paid outside their grade range
6. **Leave balance** — approved days used vs entitled days
7. **Compensation gap analysis** — gender pay gap per department
8. **Manager span of control** — direct reports per manager
9. **Tenure distribution** — employees by years of service buckets
10. **Turnover rate** — annualized attrition per department

---

## Setup

```bash
psql -h localhost -U postgres -c "CREATE DATABASE hr_db;"
psql -h localhost -U postgres -d hr_db -f schema.sql
psql -h localhost -U postgres -d hr_db -f seed.sql
psql -h localhost -U postgres -d hr_db -f queries.sql
```

---

## Interview Discussion Points

- **Why store salary in a separate history table?** → Enables `AS OF` queries without needing temporal database extensions; audit compliance; easy reporting of effective date ranges
- **Why soft delete for terminations?** → Foreign key integrity; historical reporting; re-hire scenarios; legal compliance (must retain 7 years in many jurisdictions)
- **Why separate `job_history` from employee record?** → Same reason as salary — captures promotions, role changes, department transfers with dates
