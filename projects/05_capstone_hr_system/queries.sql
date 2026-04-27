-- =============================================================================
-- Project 05 Capstone: HR & Payroll System — Business Queries
-- =============================================================================

-- 1. Full org chart traversal via recursive CTE
WITH RECURSIVE org_tree AS (
    -- Anchor: top-level (CEO, no manager)
    SELECT
        employee_id,
        first_name || ' ' || last_name AS name,
        job_title,
        manager_id,
        0                              AS depth,
        ARRAY[employee_id]             AS path
    FROM employees
    WHERE manager_id IS NULL AND terminated_at IS NULL

    UNION ALL

    SELECT
        e.employee_id,
        e.first_name || ' ' || e.last_name,
        e.job_title,
        e.manager_id,
        ot.depth + 1,
        ot.path || e.employee_id
    FROM employees e
    JOIN org_tree ot ON e.manager_id = ot.employee_id
    WHERE e.terminated_at IS NULL
)
SELECT
    REPEAT('  ', depth) || name  AS indented_name,
    job_title,
    depth                        AS org_level
FROM org_tree
ORDER BY path;

-- 2. Point-in-time salary: what was each employee paid on a specific date?
SELECT
    e.first_name || ' ' || e.last_name AS employee,
    e.job_title,
    sh.salary                          AS salary_on_date,
    sh.effective_date,
    COALESCE(sh.end_date::TEXT, 'current') AS salary_until
FROM employees e
JOIN salary_history sh ON e.employee_id = sh.employee_id
WHERE sh.effective_date <= '2022-06-30'
  AND (sh.end_date IS NULL OR sh.end_date >= '2022-06-30')
  AND e.terminated_at IS NULL
ORDER BY sh.salary DESC;

-- 3. Employees paid outside their grade band (compliance alert)
SELECT
    e.first_name || ' ' || e.last_name AS employee,
    e.job_title,
    pg.grade_code,
    pg.min_salary,
    pg.max_salary,
    sh.salary                          AS actual_salary,
    CASE
        WHEN sh.salary < pg.min_salary THEN 'BELOW BAND'
        WHEN sh.salary > pg.max_salary THEN 'ABOVE BAND'
    END                                AS compliance_issue
FROM employees e
JOIN pay_grades pg       ON e.grade_id   = pg.grade_id
JOIN salary_history sh   ON e.employee_id = sh.employee_id AND sh.end_date IS NULL
WHERE e.terminated_at IS NULL
  AND (sh.salary < pg.min_salary OR sh.salary > pg.max_salary)
ORDER BY compliance_issue, sh.salary DESC;

-- 4. Gender pay gap analysis per department
SELECT
    d.name                                                   AS department,
    ROUND(AVG(sh.salary) FILTER (WHERE e.gender = 'M'), 2)  AS avg_male_salary,
    ROUND(AVG(sh.salary) FILTER (WHERE e.gender = 'F'), 2)  AS avg_female_salary,
    ROUND(
        100.0 * (AVG(sh.salary) FILTER (WHERE e.gender = 'M')
               - AVG(sh.salary) FILTER (WHERE e.gender = 'F'))
        / NULLIF(AVG(sh.salary) FILTER (WHERE e.gender = 'M'), 0), 1
    )                                                        AS pay_gap_pct
FROM employees e
JOIN departments d      ON e.department_id = d.department_id
JOIN salary_history sh  ON e.employee_id   = sh.employee_id AND sh.end_date IS NULL
WHERE e.terminated_at IS NULL
GROUP BY d.department_id, d.name
HAVING COUNT(*) >= 2
ORDER BY pay_gap_pct DESC NULLS LAST;

-- 5. Manager span of control (direct reports per manager)
SELECT
    m.first_name || ' ' || m.last_name  AS manager,
    m.job_title,
    d.name                              AS department,
    COUNT(e.employee_id)                AS direct_reports
FROM employees e
JOIN employees m  ON e.manager_id     = m.employee_id
JOIN departments d ON m.department_id = d.department_id
WHERE e.terminated_at IS NULL
  AND m.terminated_at IS NULL
GROUP BY m.employee_id, m.first_name, m.last_name, m.job_title, d.name
ORDER BY direct_reports DESC;

-- 6. Monthly headcount trend (hires vs terminations)
WITH months AS (
    SELECT generate_series('2015-01-01'::DATE, '2024-03-01'::DATE, '1 month') AS month
)
SELECT
    TO_CHAR(mo.month, 'YYYY-MM')                              AS month,
    COUNT(e.employee_id) FILTER (
        WHERE DATE_TRUNC('month', e.hire_date) = mo.month
    )                                                         AS new_hires,
    COUNT(e.employee_id) FILTER (
        WHERE DATE_TRUNC('month', e.terminated_at) = mo.month
    )                                                         AS terminations
FROM months mo
CROSS JOIN employees e
GROUP BY mo.month
HAVING COUNT(e.employee_id) FILTER (
    WHERE DATE_TRUNC('month', e.hire_date) = mo.month
       OR DATE_TRUNC('month', e.terminated_at) = mo.month
) > 0
ORDER BY mo.month;

-- 7. Employee tenure distribution (years of service buckets)
SELECT
    CASE
        WHEN tenure_years < 1  THEN '< 1 year'
        WHEN tenure_years < 2  THEN '1–2 years'
        WHEN tenure_years < 5  THEN '2–5 years'
        WHEN tenure_years < 10 THEN '5–10 years'
        ELSE '10+ years'
    END                           AS tenure_bucket,
    COUNT(*)                      AS employee_count,
    ROUND(AVG(sh.salary), 2)      AS avg_salary
FROM (
    SELECT
        employee_id,
        EXTRACT(YEAR FROM AGE(COALESCE(terminated_at, CURRENT_DATE), hire_date))::INT AS tenure_years
    FROM employees
) t
JOIN salary_history sh ON t.employee_id = sh.employee_id AND sh.end_date IS NULL
GROUP BY tenure_bucket
ORDER BY MIN(t.tenure_years);

-- 8. Leave balance: entitled vs used per employee (annual leave only)
SELECT
    e.first_name || ' ' || e.last_name         AS employee,
    25                                          AS annual_entitlement_days,  -- configurable
    COALESCE(SUM(lr.days_requested), 0)         AS days_used,
    25 - COALESCE(SUM(lr.days_requested), 0)    AS days_remaining
FROM employees e
LEFT JOIN leave_requests lr ON e.employee_id = lr.employee_id
                            AND lr.leave_type = 'annual'
                            AND lr.status     = 'approved'
                            AND EXTRACT(YEAR FROM lr.start_date) = 2024
WHERE e.terminated_at IS NULL
GROUP BY e.employee_id, e.first_name, e.last_name
ORDER BY days_remaining ASC;

-- 9. Department payroll cost summary
SELECT
    d.name                                      AS department,
    COUNT(e.employee_id)                        AS headcount,
    SUM(sh.salary)                              AS annual_salary_cost,
    ROUND(AVG(sh.salary), 2)                    AS avg_salary,
    MIN(sh.salary)                              AS min_salary,
    MAX(sh.salary)                              AS max_salary,
    -- Payroll as % of total company payroll
    ROUND(
        100.0 * SUM(sh.salary) /
        SUM(SUM(sh.salary)) OVER (), 1
    )                                           AS pct_of_total_payroll
FROM employees e
JOIN departments d     ON e.department_id = d.department_id
JOIN salary_history sh ON e.employee_id   = sh.employee_id AND sh.end_date IS NULL
WHERE e.terminated_at IS NULL
GROUP BY d.department_id, d.name
ORDER BY annual_salary_cost DESC;

-- 10. Annualized turnover rate per department
WITH dept_stats AS (
    SELECT
        department_id,
        COUNT(*) FILTER (WHERE terminated_at IS NOT NULL
                           AND terminated_at >= CURRENT_DATE - INTERVAL '1 year') AS leavers,
        COUNT(*) AS total_headcount
    FROM employees
    GROUP BY department_id
)
SELECT
    d.name,
    ds.total_headcount,
    ds.leavers,
    ROUND(100.0 * ds.leavers / NULLIF(ds.total_headcount, 0), 1) AS turnover_rate_pct
FROM dept_stats ds
JOIN departments d ON ds.department_id = d.department_id
ORDER BY turnover_rate_pct DESC;
