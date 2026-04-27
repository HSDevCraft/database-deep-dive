# System Design Module 01 — ER Diagrams and Schema Design

> Turn business requirements into clean, production-grade database schemas.

---

## Learning Objectives

- Identify entities, attributes, and relationships from requirements
- Express cardinality correctly (1:1, 1:N, M:N)
- Translate ER diagrams into SQL DDL
- Apply constraints and referential integrity
- Design real-world schemas for common interview scenarios

---

## 🎯 Interviewer Lens

Schema design questions test whether you can:
1. Extract the right entities from vague requirements ("design a database for Airbnb")
2. Choose the right cardinality and know when junction tables are needed
3. Apply appropriate constraints (NOT NULL, UNIQUE, FK, CHECK)
4. Think about data types, storage efficiency, and indexing upfront

---

## 1. ER Diagram Notation

### Entity
A "thing" in the domain that has data associated with it.

```
┌──────────────────┐
│     Employee     │  ← Entity
├──────────────────┤
│ employee_id (PK) │  ← Primary key attribute
│ first_name       │  ← Regular attribute
│ last_name        │
│ email (UNIQUE)   │  ← Unique attribute
│ hire_date        │
└──────────────────┘
```

### Relationship and Cardinality

```
Employee ──────< Department    (Many employees to one department)
Employee >──────< Project      (Many employees to many projects)
Employee |──────| Profile      (One employee to one profile)

Notation:
|   = exactly one
>< = many
o   = zero or one (optional)
```

### Weak Entity
An entity that cannot exist without another entity (identified by its parent's PK):

```
┌──────────────┐       ┌══════════════════╗
│    Order     │──────<║   Order_Item     ║  ← Weak entity
├──────────────┤       ╠══════════════════╣
│ order_id (PK)│       ║ order_id (PK,FK) ║
│ customer_id  │       ║ line_num (PK)    ║  ← Partial key
└──────────────┘       ║ product_id (FK)  ║
                       ║ quantity         ║
                       ╚══════════════════╝
```

---

## 2. Translating Requirements → Schema

### Step-by-Step Process

**Given requirement:** "Design a database for a university course enrollment system."

**Step 1: Extract entities**
- Student, Course, Professor, Department, Enrollment, Semester

**Step 2: Identify attributes for each entity**
```
Student:    student_id, name, email, dob, major, enrollment_year
Course:     course_id, title, credits, description, department_id
Professor:  professor_id, name, email, title, department_id
Enrollment: student_id, course_id, semester_id, grade, enrollment_date
Semester:   semester_id, year, term (Fall/Spring/Summer), start_date, end_date
Department: department_id, name, head_professor_id
```

**Step 3: Identify relationships and cardinality**
```
Student     →  Department     (M:1 — student has one major dept)
Course      →  Department     (M:1 — course belongs to one dept)
Professor   →  Department     (M:1 — professor belongs to one dept)
Student     ↔  Course         (M:N via Enrollment)
Course      →  Professor      (M:1 — each section taught by one professor)
Department  →  Professor      (1:1 for head_professor — optional)
```

**Step 4: Identify constraints**
- Student email: UNIQUE, NOT NULL
- Grade: CHECK (grade IN ('A', 'B', 'C', 'D', 'F', 'W', 'I'))
- Credits: CHECK (credits BETWEEN 1 AND 6)
- Enrollment is unique per (student, course, semester)

---

## 3. SQL DDL — University Schema

```sql
-- Departments (no FK dependencies yet)
CREATE TABLE departments (
    department_id   SERIAL PRIMARY KEY,
    dept_name       VARCHAR(100) NOT NULL,
    dept_code       CHAR(4) UNIQUE NOT NULL,
    building        VARCHAR(50),
    budget          NUMERIC(12,2) CHECK (budget >= 0)
);

-- Professors
CREATE TABLE professors (
    professor_id    SERIAL PRIMARY KEY,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    email           VARCHAR(100) UNIQUE NOT NULL,
    hire_date       DATE NOT NULL DEFAULT CURRENT_DATE,
    title           VARCHAR(50) CHECK (title IN ('Lecturer', 'Assistant Professor', 'Associate Professor', 'Professor')),
    department_id   INT NOT NULL REFERENCES departments(department_id),
    salary          NUMERIC(10,2) CHECK (salary > 0)
);

-- Add head_professor FK after professors table exists
ALTER TABLE departments
    ADD COLUMN head_professor_id INT REFERENCES professors(professor_id);

-- Students
CREATE TABLE students (
    student_id      SERIAL PRIMARY KEY,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    email           VARCHAR(100) UNIQUE NOT NULL,
    date_of_birth   DATE NOT NULL,
    enrollment_year SMALLINT NOT NULL,
    major_dept_id   INT REFERENCES departments(department_id),
    gpa             NUMERIC(3,2) CHECK (gpa BETWEEN 0 AND 4.0),
    status          VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'graduated', 'withdrawn', 'suspended'))
);

-- Semesters
CREATE TABLE semesters (
    semester_id     SERIAL PRIMARY KEY,
    academic_year   SMALLINT NOT NULL,
    term            VARCHAR(10) NOT NULL CHECK (term IN ('Fall', 'Spring', 'Summer')),
    start_date      DATE NOT NULL,
    end_date        DATE NOT NULL,
    UNIQUE (academic_year, term),
    CONSTRAINT valid_dates CHECK (end_date > start_date)
);

-- Courses
CREATE TABLE courses (
    course_id       SERIAL PRIMARY KEY,
    course_code     VARCHAR(10) UNIQUE NOT NULL,   -- e.g., 'CS101'
    title           VARCHAR(200) NOT NULL,
    credits         SMALLINT NOT NULL CHECK (credits BETWEEN 1 AND 6),
    description     TEXT,
    department_id   INT NOT NULL REFERENCES departments(department_id),
    prerequisites   INT[] DEFAULT '{}'             -- array of course_ids (PostgreSQL)
);

-- Course Sections (a course offered in a specific semester by a professor)
CREATE TABLE course_sections (
    section_id      SERIAL PRIMARY KEY,
    course_id       INT NOT NULL REFERENCES courses(course_id),
    semester_id     INT NOT NULL REFERENCES semesters(semester_id),
    professor_id    INT NOT NULL REFERENCES professors(professor_id),
    room            VARCHAR(20),
    max_capacity    INT NOT NULL DEFAULT 30 CHECK (max_capacity > 0),
    UNIQUE (course_id, semester_id, professor_id)  -- prevent duplicate sections
);

-- Enrollments (M:N junction table for students ↔ course sections)
CREATE TABLE enrollments (
    enrollment_id   SERIAL PRIMARY KEY,
    student_id      INT NOT NULL REFERENCES students(student_id),
    section_id      INT NOT NULL REFERENCES course_sections(section_id),
    enrollment_date DATE NOT NULL DEFAULT CURRENT_DATE,
    grade           CHAR(2) CHECK (grade IN ('A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F', 'W', 'I')),
    UNIQUE (student_id, section_id)                -- student can't enroll twice
);

-- Indexes for common queries
CREATE INDEX idx_enrollments_student ON enrollments(student_id);
CREATE INDEX idx_enrollments_section ON enrollments(section_id);
CREATE INDEX idx_courses_department  ON courses(department_id);
CREATE INDEX idx_sections_semester   ON course_sections(semester_id);
CREATE INDEX idx_sections_professor  ON course_sections(professor_id);
```

---

## 4. Common Schema Patterns

### Audit Trail Pattern

```sql
-- Add audit columns to any table
ALTER TABLE orders ADD COLUMN created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE orders ADD COLUMN updated_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE orders ADD COLUMN created_by  INT REFERENCES users(user_id);
ALTER TABLE orders ADD COLUMN updated_by  INT REFERENCES users(user_id);

-- Auto-update updated_at with a trigger (PostgreSQL)
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_orders_updated_at
BEFORE UPDATE ON orders
FOR EACH ROW EXECUTE FUNCTION update_updated_at();
```

### Soft Delete Pattern

```sql
-- Instead of DELETE, mark as deleted
ALTER TABLE users ADD COLUMN deleted_at TIMESTAMP;
ALTER TABLE users ADD COLUMN is_deleted  BOOLEAN DEFAULT FALSE;

-- Query active users only
SELECT * FROM users WHERE is_deleted = FALSE;

-- Partial index for performance
CREATE INDEX idx_users_active ON users(user_id) WHERE is_deleted = FALSE;
```

### Status Machine Pattern

```sql
CREATE TABLE orders (
    order_id  SERIAL PRIMARY KEY,
    status    VARCHAR(20) NOT NULL DEFAULT 'pending'
              CHECK (status IN ('pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled', 'refunded')),
    -- Status history tracked in a separate table:
);

CREATE TABLE order_status_history (
    history_id  SERIAL PRIMARY KEY,
    order_id    INT NOT NULL REFERENCES orders(order_id),
    old_status  VARCHAR(20),
    new_status  VARCHAR(20) NOT NULL,
    changed_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    changed_by  INT REFERENCES users(user_id),
    notes       TEXT
);
```

### Polymorphic Relationships

```sql
-- Comments can belong to posts, videos, or products
CREATE TABLE comments (
    comment_id    SERIAL PRIMARY KEY,
    content       TEXT NOT NULL,
    author_id     INT NOT NULL REFERENCES users(user_id),
    entity_type   VARCHAR(20) NOT NULL CHECK (entity_type IN ('post', 'video', 'product')),
    entity_id     INT NOT NULL,  -- no FK constraint (polymorphic)
    created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_comments_entity ON comments(entity_type, entity_id);
```

---

## 5. Schema Design Interview Checklist

When designing a schema in an interview:

1. **Ask clarifying questions** — "What are the main operations? Heavy reads or writes? How many records?"
2. **Start with entities** — nouns in the requirements
3. **Define primary keys** — surrogate (SERIAL/UUID) vs natural (email, ISBN)
4. **Add foreign keys** — establish relationships, discuss cascade behavior
5. **Add constraints** — NOT NULL, UNIQUE, CHECK — "what values are invalid?"
6. **Consider indexes** — FK columns, frequently filtered columns
7. **Think about scale** — will this table have 1M+ rows? Add partitioning hints.
8. **Discuss trade-offs** — normalization vs denormalization for query performance

---

## Interview Insights

- **"Design a database for [product]"** — start by listing the main use cases, then derive entities
- **Always add created_at/updated_at** — real production schemas almost always need these
- **UUID vs SERIAL:** UUID is better for distributed systems (no coordination needed); SERIAL is simpler for single-server
- **Junction tables need their own PK** — `SERIAL PRIMARY KEY` on the junction + UNIQUE constraint on the FK pair
- **CHECK constraints** are often forgotten — interviewers notice when you add them (shows production thinking)
- **ON DELETE behavior:** `CASCADE` (delete children), `RESTRICT`/`NO ACTION` (prevent orphan), `SET NULL` (nullify FK) — always discuss this for critical relationships
