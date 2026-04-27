-- =============================================================================
-- Project 05 Capstone: HR & Payroll System — Schema
-- Database: PostgreSQL 16
-- =============================================================================

CREATE TABLE IF NOT EXISTS departments (
    department_id   SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL,
    code            VARCHAR(10) UNIQUE NOT NULL,
    cost_center     VARCHAR(20),
    parent_id       INT REFERENCES departments(department_id),
    head_count      INT DEFAULT 0  -- denormalized, updated by trigger
);

CREATE TABLE IF NOT EXISTS pay_grades (
    grade_id        SERIAL PRIMARY KEY,
    grade_code      VARCHAR(10) UNIQUE NOT NULL,  -- L1, L2, L3, SWE-1, etc.
    min_salary      NUMERIC(12,2) NOT NULL,
    max_salary      NUMERIC(12,2) NOT NULL,
    CHECK (min_salary < max_salary)
);

CREATE TABLE IF NOT EXISTS employees (
    employee_id     SERIAL PRIMARY KEY,
    emp_number      VARCHAR(20) UNIQUE NOT NULL,  -- e.g. EMP-0001
    first_name      VARCHAR(100) NOT NULL,
    last_name       VARCHAR(100) NOT NULL,
    email           VARCHAR(200) UNIQUE NOT NULL,
    gender          CHAR(1) CHECK (gender IN ('M', 'F', 'X')),
    dob             DATE,
    hire_date       DATE NOT NULL,
    terminated_at   DATE,                          -- soft delete: NULL = active
    department_id   INT NOT NULL REFERENCES departments(department_id),
    manager_id      INT REFERENCES employees(employee_id),
    job_title       VARCHAR(150) NOT NULL,
    grade_id        INT REFERENCES pay_grades(grade_id),
    employment_type VARCHAR(20) DEFAULT 'full-time'
                    CHECK (employment_type IN ('full-time','part-time','contractor')),
    created_at      TIMESTAMP DEFAULT NOW(),
    updated_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS salary_history (
    salary_id       SERIAL PRIMARY KEY,
    employee_id     INT NOT NULL REFERENCES employees(employee_id),
    effective_date  DATE NOT NULL,
    end_date        DATE,                          -- NULL = current salary
    salary          NUMERIC(12,2) NOT NULL CHECK (salary > 0),
    reason          VARCHAR(100),                  -- 'hire', 'promotion', 'merit', 'correction'
    approved_by     INT REFERENCES employees(employee_id),
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS job_history (
    history_id      SERIAL PRIMARY KEY,
    employee_id     INT NOT NULL REFERENCES employees(employee_id),
    effective_date  DATE NOT NULL,
    end_date        DATE,
    job_title       VARCHAR(150) NOT NULL,
    department_id   INT NOT NULL REFERENCES departments(department_id),
    grade_id        INT REFERENCES pay_grades(grade_id)
);

CREATE TABLE IF NOT EXISTS benefits (
    benefit_id      SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL,
    type            VARCHAR(50),                   -- 'health', 'dental', 'pension', '401k'
    employee_cost   NUMERIC(10,2) DEFAULT 0,       -- per-paycheck deduction
    employer_cost   NUMERIC(10,2) DEFAULT 0
);

CREATE TABLE IF NOT EXISTS employee_benefits (
    employee_id     INT NOT NULL REFERENCES employees(employee_id),
    benefit_id      INT NOT NULL REFERENCES benefits(benefit_id),
    enrolled_date   DATE NOT NULL,
    cancelled_date  DATE,
    PRIMARY KEY     (employee_id, benefit_id)
);

CREATE TABLE IF NOT EXISTS leave_requests (
    leave_id        SERIAL PRIMARY KEY,
    employee_id     INT NOT NULL REFERENCES employees(employee_id),
    leave_type      VARCHAR(30) CHECK (leave_type IN ('annual','sick','maternity','paternity','unpaid')),
    start_date      DATE NOT NULL,
    end_date        DATE NOT NULL,
    days_requested  NUMERIC(4,1) NOT NULL,
    status          VARCHAR(20) DEFAULT 'pending'
                    CHECK (status IN ('pending','approved','rejected','cancelled')),
    approved_by     INT REFERENCES employees(employee_id),
    requested_at    TIMESTAMP DEFAULT NOW(),
    CHECK (end_date >= start_date)
);

CREATE TABLE IF NOT EXISTS payroll_runs (
    run_id          SERIAL PRIMARY KEY,
    pay_period_start DATE NOT NULL,
    pay_period_end   DATE NOT NULL,
    processed_at    TIMESTAMP,
    status          VARCHAR(20) DEFAULT 'draft' CHECK (status IN ('draft','processing','completed','cancelled'))
);

CREATE TABLE IF NOT EXISTS payroll_entries (
    entry_id        SERIAL PRIMARY KEY,
    run_id          INT NOT NULL REFERENCES payroll_runs(run_id),
    employee_id     INT NOT NULL REFERENCES employees(employee_id),
    gross_pay       NUMERIC(12,2) NOT NULL,
    tax_deduction   NUMERIC(10,2) NOT NULL DEFAULT 0,
    benefit_deduction NUMERIC(10,2) NOT NULL DEFAULT 0,
    other_deduction NUMERIC(10,2) NOT NULL DEFAULT 0,
    net_pay         NUMERIC(12,2) GENERATED ALWAYS AS
                    (gross_pay - tax_deduction - benefit_deduction - other_deduction) STORED,
    UNIQUE (run_id, employee_id)
);

-- Indexes
CREATE INDEX idx_emp_department   ON employees(department_id);
CREATE INDEX idx_emp_manager      ON employees(manager_id);
CREATE INDEX idx_emp_active       ON employees(hire_date) WHERE terminated_at IS NULL;
CREATE INDEX idx_salary_employee  ON salary_history(employee_id, effective_date DESC);
CREATE INDEX idx_salary_current   ON salary_history(employee_id) WHERE end_date IS NULL;
CREATE INDEX idx_leave_employee   ON leave_requests(employee_id);
CREATE INDEX idx_leave_status     ON leave_requests(status, start_date);
CREATE INDEX idx_payroll_entry    ON payroll_entries(employee_id, run_id);

-- View: current salary per employee
CREATE OR REPLACE VIEW v_current_salary AS
SELECT e.employee_id, e.first_name, e.last_name, e.job_title,
       d.name AS department, pg.grade_code,
       sh.salary, sh.effective_date AS salary_since
FROM employees e
JOIN departments d ON e.department_id = d.department_id
LEFT JOIN pay_grades pg ON e.grade_id = pg.grade_id
LEFT JOIN salary_history sh ON e.employee_id = sh.employee_id AND sh.end_date IS NULL
WHERE e.terminated_at IS NULL;
