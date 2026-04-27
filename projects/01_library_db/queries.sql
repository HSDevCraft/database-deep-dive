-- =============================================================================
-- Project 01: Library Management System — Business Queries
-- =============================================================================

-- 1. Books currently on loan (overdue first)
SELECT
    b.title,
    m.name              AS borrower,
    l.loan_date,
    l.due_date,
    CURRENT_DATE - l.due_date AS days_overdue
FROM loans l
JOIN copies c  ON l.copy_id   = c.copy_id
JOIN books b   ON c.book_id   = b.book_id
JOIN members m ON l.member_id = m.member_id
WHERE l.return_date IS NULL
ORDER BY days_overdue DESC;

-- 2. Most borrowed books (all time)
SELECT
    b.title,
    b.isbn,
    COUNT(l.loan_id) AS times_borrowed
FROM books b
JOIN copies c ON b.book_id = c.book_id
JOIN loans l  ON c.copy_id = l.copy_id
GROUP BY b.book_id, b.title, b.isbn
ORDER BY times_borrowed DESC
LIMIT 10;

-- 3. Members with active loans and outstanding fines
SELECT
    m.name,
    m.email,
    COUNT(l.loan_id)    AS active_loans,
    SUM(l.fine_amount)  AS total_fines
FROM members m
JOIN loans l ON m.member_id = l.member_id
WHERE l.return_date IS NULL
GROUP BY m.member_id, m.name, m.email
ORDER BY total_fines DESC;

-- 4. Available copies per book right now
SELECT * FROM v_book_availability ORDER BY available_copies DESC;

-- 5. Members who have never borrowed a book (potential re-engagement)
SELECT m.member_id, m.name, m.email, m.joined_date
FROM members m
LEFT JOIN loans l ON m.member_id = l.member_id
WHERE l.loan_id IS NULL AND m.status = 'active'
ORDER BY m.joined_date;

-- 6. Monthly loans trend (last 12 months)
SELECT
    TO_CHAR(loan_date, 'YYYY-MM')   AS month,
    COUNT(*)                         AS loans_issued,
    COUNT(CASE WHEN return_date IS NULL THEN 1 END) AS still_active
FROM loans
WHERE loan_date >= CURRENT_DATE - INTERVAL '12 months'
GROUP BY TO_CHAR(loan_date, 'YYYY-MM')
ORDER BY month;

-- 7. Authors with most books in catalog
SELECT
    a.name,
    a.nationality,
    COUNT(ba.book_id) AS book_count
FROM authors a
JOIN book_authors ba ON a.author_id = ba.author_id
GROUP BY a.author_id, a.name, a.nationality
ORDER BY book_count DESC;

-- 8. Most loyal members (most borrows, with return rate)
SELECT
    m.name,
    COUNT(l.loan_id)                                             AS total_loans,
    COUNT(l.return_date)                                         AS returned,
    ROUND(100.0 * COUNT(l.return_date) / NULLIF(COUNT(*), 0), 1) AS return_rate_pct
FROM members m
JOIN loans l ON m.member_id = l.member_id
GROUP BY m.member_id, m.name
ORDER BY total_loans DESC;

-- 9. Books with all copies currently on loan (fully checked out)
SELECT b.title, COUNT(c.copy_id) AS total_copies
FROM books b
JOIN copies c ON b.book_id = c.book_id
WHERE c.condition != 'withdrawn'
GROUP BY b.book_id, b.title
HAVING COUNT(c.copy_id) = (
    SELECT COUNT(l2.loan_id)
    FROM loans l2
    JOIN copies c2 ON l2.copy_id = c2.copy_id
    WHERE c2.book_id = b.book_id AND l2.return_date IS NULL
);

-- 10. Genre popularity by loans per copy (normalized popularity)
SELECT
    b.genre,
    COUNT(l.loan_id)    AS total_loans,
    COUNT(DISTINCT c.copy_id) AS total_copies,
    ROUND(COUNT(l.loan_id)::NUMERIC / NULLIF(COUNT(DISTINCT c.copy_id), 0), 2) AS loans_per_copy
FROM books b
JOIN copies c ON b.book_id = c.book_id
LEFT JOIN loans l ON c.copy_id = l.copy_id
WHERE b.genre IS NOT NULL
GROUP BY b.genre
ORDER BY loans_per_copy DESC;

-- 11. Calculate overdue fines (update stale fine_amounts)
UPDATE loans
SET fine_amount = (CURRENT_DATE - due_date) * 0.50   -- $0.50 per day
WHERE return_date IS NULL
  AND CURRENT_DATE > due_date
  AND fine_amount < (CURRENT_DATE - due_date) * 0.50; -- only increase

-- 12. Member borrowing history with running loan count
SELECT
    m.name,
    l.loan_date,
    b.title,
    ROW_NUMBER() OVER (PARTITION BY m.member_id ORDER BY l.loan_date) AS loan_number,
    COUNT(*) OVER (PARTITION BY m.member_id)                          AS total_loans
FROM members m
JOIN loans l  ON m.member_id = l.member_id
JOIN copies c ON l.copy_id = c.copy_id
JOIN books b  ON c.book_id = b.book_id
ORDER BY m.name, l.loan_date;
