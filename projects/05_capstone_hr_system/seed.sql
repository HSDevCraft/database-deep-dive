-- =============================================================================
-- Project 05 Capstone: HR & Payroll System — Seed Data
-- =============================================================================

INSERT INTO departments (name, code, cost_center, parent_id) VALUES
    ('Executive',       'EXEC', 'CC-001', NULL),
    ('Engineering',     'ENG',  'CC-010', NULL),
    ('Product',         'PROD', 'CC-020', NULL),
    ('Data',            'DATA', 'CC-030', 2),    -- under Engineering
    ('Platform',        'PLAT', 'CC-040', 2),    -- under Engineering
    ('Sales',           'SALE', 'CC-050', NULL),
    ('Marketing',       'MKT',  'CC-060', NULL),
    ('Finance',         'FIN',  'CC-070', NULL),
    ('Human Resources', 'HR',   'CC-080', NULL);

INSERT INTO pay_grades (grade_code, min_salary, max_salary) VALUES
    ('L1',     45000,  70000),
    ('L2',     65000,  95000),
    ('L3',     85000, 125000),
    ('L4',    110000, 160000),
    ('L5',    145000, 220000),
    ('MGR',   100000, 180000),
    ('DIR',   160000, 280000),
    ('VP',    200000, 400000),
    ('EXEC',  300000, 800000);

INSERT INTO employees (emp_number, first_name, last_name, email, gender, dob, hire_date, department_id, manager_id, job_title, grade_id, employment_type) VALUES
    ('EMP-0001','Sarah',  'Chen',    'sarah.chen@co.com',    'F','1975-03-15','2015-01-05', 1, NULL,  'CEO',                     9, 'full-time'),
    ('EMP-0002','Marcus', 'Johnson', 'marcus.j@co.com',      'M','1978-07-22','2015-06-01', 2, 1,    'VP of Engineering',        8, 'full-time'),
    ('EMP-0003','Priya',  'Sharma',  'priya.s@co.com',       'F','1982-11-05','2016-03-15', 3, 1,    'VP of Product',            8, 'full-time'),
    ('EMP-0004','James',  'Wilson',  'james.w@co.com',       'M','1985-04-18','2017-01-10', 2, 2,    'Engineering Director',     7, 'full-time'),
    ('EMP-0005','Luna',   'Park',    'luna.p@co.com',        'F','1987-09-30','2017-08-01', 4, 2,    'Director of Data',         7, 'full-time'),
    ('EMP-0006','Derek',  'Adams',   'derek.a@co.com',       'M','1988-02-14','2018-02-01', 2, 4,    'Engineering Manager',      6, 'full-time'),
    ('EMP-0007','Aisha',  'Patel',   'aisha.p@co.com',       'F','1990-06-20','2018-05-15', 4, 5,    'Data Engineering Manager', 6, 'full-time'),
    ('EMP-0008','Tom',    'Harris',  'tom.h@co.com',         'M','1991-01-12','2019-01-07', 2, 6,    'Senior Software Engineer', 4, 'full-time'),
    ('EMP-0009','Fatima', 'Okafor',  'fatima.o@co.com',      'F','1992-08-25','2019-04-01', 4, 7,    'Senior Data Engineer',     4, 'full-time'),
    ('EMP-0010','Liam',   'Brown',   'liam.b@co.com',        'M','1993-12-03','2020-01-13', 2, 6,    'Software Engineer',        3, 'full-time'),
    ('EMP-0011','Maya',   'Scott',   'maya.s@co.com',        'F','1994-05-17','2020-06-01', 4, 7,    'Data Engineer',            3, 'full-time'),
    ('EMP-0012','Noah',   'Evans',   'noah.e@co.com',        'M','1995-03-29','2021-02-01', 2, 6,    'Software Engineer',        2, 'full-time'),
    ('EMP-0013','Zoe',    'Green',   'zoe.g@co.com',         'F','1996-10-08','2021-07-15', 5, 4,    'DevOps Engineer',          3, 'full-time'),
    ('EMP-0014','Raj',    'Mehta',   'raj.m@co.com',         'M','1990-04-22','2019-09-01', 4, 7,    'Data Analyst',             3, 'full-time'),
    ('EMP-0015','Emma',   'White',   'emma.w@co.com',        'F','1997-07-14','2022-03-01', 2, 6,    'Junior Engineer',          1, 'full-time'),
    ('EMP-0016','Carlos', 'Rivera',  'carlos.r@co.com',      'M','1985-11-30','2016-09-01', 6, 1,    'VP of Sales',              8, 'full-time'),
    ('EMP-0017','Nina',   'Torres',  'nina.t@co.com',        'F','1988-03-11','2018-01-15', 7, 1,    'Marketing Director',       7, 'full-time'),
    ('EMP-0018','Chris',  'Murphy',  'chris.m@co.com',       'M','1980-08-05','2015-09-01', 8, 1,    'CFO',                      9, 'full-time'),
    ('EMP-0019','Sophie', 'Walker',  'sophie.w@co.com',      'F','1986-02-28','2017-05-01', 9, 1,    'HR Director',              7, 'full-time'),
    -- Terminated employee (for history/turnover analysis)
    ('EMP-0020','Alex',   'Turner',  'alex.t@co.com',        'M','1993-06-15','2020-03-01', 2, 6,    'Software Engineer',        2, 'full-time');

UPDATE employees SET terminated_at = '2023-08-31' WHERE employee_id = 20;

INSERT INTO salary_history (employee_id, effective_date, end_date, salary, reason) VALUES
    -- Current salaries (end_date IS NULL)
    (1,  '2023-01-01', NULL, 520000.00, 'annual_review'),
    (2,  '2023-01-01', NULL, 285000.00, 'annual_review'),
    (3,  '2023-01-01', NULL, 275000.00, 'annual_review'),
    (4,  '2023-06-01', NULL, 195000.00, 'promotion'),
    (5,  '2023-06-01', NULL, 185000.00, 'promotion'),
    (6,  '2023-01-01', NULL, 148000.00, 'annual_review'),
    (7,  '2023-01-01', NULL, 142000.00, 'annual_review'),
    (8,  '2023-06-01', NULL, 148000.00, 'merit'),
    (9,  '2023-01-01', NULL, 145000.00, 'annual_review'),
    (10, '2023-01-01', NULL, 115000.00, 'annual_review'),
    (11, '2023-01-01', NULL, 110000.00, 'annual_review'),
    (12, '2023-06-01', NULL,  88000.00, 'merit'),
    (13, '2023-01-01', NULL, 105000.00, 'annual_review'),
    (14, '2023-01-01', NULL,  95000.00, 'annual_review'),
    (15, '2022-03-01', NULL,  68000.00, 'hire'),
    (16, '2023-01-01', NULL, 260000.00, 'annual_review'),
    (17, '2023-01-01', NULL, 172000.00, 'annual_review'),
    (18, '2023-01-01', NULL, 310000.00, 'annual_review'),
    (19, '2023-01-01', NULL, 168000.00, 'annual_review'),
    -- Historical salaries for analysis
    (8,  '2019-01-07', '2021-12-31',  95000.00, 'hire'),
    (8,  '2022-01-01', '2023-05-31', 125000.00, 'promotion'),
    (10, '2020-01-13', '2022-12-31',  90000.00, 'hire'),
    -- Terminated employee history
    (20, '2020-03-01', '2021-12-31',  80000.00, 'hire'),
    (20, '2022-01-01', '2023-08-31',  88000.00, 'merit');

INSERT INTO benefits (name, type, employee_cost, employer_cost) VALUES
    ('Health Insurance - Standard', 'health',   250.00, 750.00),
    ('Health Insurance - Premium',  'health',   450.00, 1050.00),
    ('Dental Plan',                 'dental',    25.00,   75.00),
    ('401k Matching',               'pension',    0.00,  200.00),
    ('Life Insurance',              'insurance',  15.00,   35.00);

INSERT INTO employee_benefits (employee_id, benefit_id, enrolled_date) VALUES
    (1,2,'2015-01-05'),(1,3,'2015-01-05'),(1,4,'2015-01-05'),(1,5,'2015-01-05'),
    (2,2,'2015-06-01'),(2,3,'2015-06-01'),(2,4,'2015-06-01'),
    (8,1,'2019-01-07'),(8,3,'2019-01-07'),(8,4,'2019-01-07'),
    (10,1,'2020-01-13'),(10,3,'2020-01-13'),(10,4,'2020-01-13'),
    (15,1,'2022-03-01'),(15,3,'2022-03-01');

INSERT INTO leave_requests (employee_id, leave_type, start_date, end_date, days_requested, status, approved_by) VALUES
    (10, 'annual',   '2024-01-15', '2024-01-19', 5,   'approved', 6),
    (11, 'sick',     '2024-02-05', '2024-02-07', 3,   'approved', 7),
    (12, 'annual',   '2024-03-04', '2024-03-08', 5,   'approved', 6),
    (15, 'annual',   '2024-03-18', '2024-03-22', 5,   'pending',  NULL),
    (8,  'maternity','2024-04-01', '2024-06-30', 65,  'approved', 4),
    (14, 'annual',   '2024-02-19', '2024-02-23', 5,   'approved', 7);
