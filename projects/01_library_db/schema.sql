-- =============================================================================
-- Project 01: Library Management System — Schema
-- Database: PostgreSQL 16
-- =============================================================================

CREATE TABLE IF NOT EXISTS authors (
    author_id   SERIAL PRIMARY KEY,
    name        VARCHAR(150) NOT NULL,
    nationality VARCHAR(50),
    birth_year  SMALLINT CHECK (birth_year BETWEEN 1000 AND EXTRACT(YEAR FROM CURRENT_DATE))
);

CREATE TABLE IF NOT EXISTS books (
    book_id     SERIAL PRIMARY KEY,
    isbn        VARCHAR(20) UNIQUE NOT NULL,
    title       VARCHAR(300) NOT NULL,
    genre       VARCHAR(50),
    publisher   VARCHAR(150),
    pub_year    SMALLINT,
    language    VARCHAR(30) DEFAULT 'English',
    pages       INT CHECK (pages > 0)
);

CREATE TABLE IF NOT EXISTS book_authors (
    book_id     INT NOT NULL REFERENCES books(book_id) ON DELETE CASCADE,
    author_id   INT NOT NULL REFERENCES authors(author_id) ON DELETE RESTRICT,
    role        VARCHAR(30) DEFAULT 'Author',  -- Author, Co-Author, Editor, Translator
    PRIMARY KEY (book_id, author_id)
);

CREATE TABLE IF NOT EXISTS members (
    member_id   SERIAL PRIMARY KEY,
    name        VARCHAR(150) NOT NULL,
    email       VARCHAR(150) UNIQUE NOT NULL,
    phone       VARCHAR(20),
    address     TEXT,
    joined_date DATE NOT NULL DEFAULT CURRENT_DATE,
    expiry_date DATE,
    status      VARCHAR(20) NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'suspended', 'expired'))
);

CREATE TABLE IF NOT EXISTS copies (
    copy_id     SERIAL PRIMARY KEY,
    book_id     INT NOT NULL REFERENCES books(book_id) ON DELETE RESTRICT,
    barcode     VARCHAR(50) UNIQUE,
    condition   VARCHAR(20) NOT NULL DEFAULT 'good'
                CHECK (condition IN ('new', 'good', 'fair', 'poor', 'withdrawn')),
    acquired_on DATE NOT NULL DEFAULT CURRENT_DATE,
    location    VARCHAR(50)  -- shelf/section identifier
);

CREATE TABLE IF NOT EXISTS loans (
    loan_id       SERIAL PRIMARY KEY,
    copy_id       INT NOT NULL REFERENCES copies(copy_id),
    member_id     INT NOT NULL REFERENCES members(member_id),
    loan_date     DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date      DATE NOT NULL,
    return_date   DATE,
    fine_amount   NUMERIC(8,2) DEFAULT 0.00 CHECK (fine_amount >= 0),
    CONSTRAINT valid_dates CHECK (due_date > loan_date),
    CONSTRAINT return_after_loan CHECK (return_date IS NULL OR return_date >= loan_date)
);

-- Indexes for common query patterns
CREATE INDEX idx_loans_copy_id    ON loans(copy_id);
CREATE INDEX idx_loans_member_id  ON loans(member_id);
CREATE INDEX idx_loans_due_date   ON loans(due_date) WHERE return_date IS NULL;  -- active loans
CREATE INDEX idx_copies_book_id   ON copies(book_id);
CREATE INDEX idx_book_authors_author ON book_authors(author_id);

-- View: active loans (not yet returned)
CREATE OR REPLACE VIEW v_active_loans AS
SELECT
    l.loan_id,
    m.name          AS member_name,
    m.email,
    b.title         AS book_title,
    b.isbn,
    l.loan_date,
    l.due_date,
    CURRENT_DATE - l.due_date AS days_overdue,
    CASE WHEN CURRENT_DATE > l.due_date THEN 'OVERDUE' ELSE 'On Time' END AS status
FROM loans l
JOIN copies c  ON l.copy_id   = c.copy_id
JOIN books b   ON c.book_id   = b.book_id
JOIN members m ON l.member_id = m.member_id
WHERE l.return_date IS NULL;

-- View: book availability
CREATE OR REPLACE VIEW v_book_availability AS
SELECT
    b.book_id,
    b.title,
    b.isbn,
    COUNT(c.copy_id)                                     AS total_copies,
    COUNT(c.copy_id) FILTER (WHERE active.loan_id IS NULL
                              AND c.condition != 'withdrawn') AS available_copies
FROM books b
JOIN copies c ON b.book_id = c.book_id
LEFT JOIN LATERAL (
    SELECT loan_id FROM loans l
    WHERE l.copy_id = c.copy_id AND l.return_date IS NULL
    LIMIT 1
) active ON TRUE
GROUP BY b.book_id, b.title, b.isbn;
