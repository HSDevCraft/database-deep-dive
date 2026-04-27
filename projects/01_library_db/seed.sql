-- =============================================================================
-- Project 01: Library Management System — Seed Data
-- =============================================================================

INSERT INTO authors (name, nationality, birth_year) VALUES
    ('George Orwell',       'British',    1903),
    ('J.K. Rowling',        'British',    1965),
    ('Gabriel Garcia Marquez','Colombian', 1927),
    ('Toni Morrison',       'American',   1931),
    ('Haruki Murakami',     'Japanese',   1949),
    ('Chimamanda Adichie',  'Nigerian',   1977),
    ('Cormac McCarthy',     'American',   1933),
    ('Zadie Smith',         'British',    1975);

INSERT INTO books (isbn, title, genre, publisher, pub_year, pages) VALUES
    ('978-0-452-28423-4', '1984',                          'Dystopian',       'Secker & Warburg',    1949, 328),
    ('978-0-439-70818-8', 'Harry Potter and the Sorcerer''s Stone','Fantasy', 'Bloomsbury',          1997, 309),
    ('978-0-06-088328-7', 'One Hundred Years of Solitude', 'Magical Realism', 'Harper & Row',        1967, 417),
    ('978-1-4000-7865-7', 'Beloved',                       'Literary Fiction','Alfred A. Knopf',     1987, 321),
    ('978-0-37-572020-1', 'Norwegian Wood',                'Literary Fiction','Kodansha',            1987, 296),
    ('978-1-4000-6552-7', 'Purple Hibiscus',               'Literary Fiction','Algonquin Books',     2003, 307),
    ('978-0-30-726543-1', 'The Road',                      'Post-Apocalyptic','Alfred A. Knopf',     2006, 287),
    ('978-0-37-570020-3', 'White Teeth',                   'Literary Fiction','Hamish Hamilton',     2000, 480),
    ('978-0-45-228423-1', 'Animal Farm',                   'Dystopian',       'Secker & Warburg',    1945, 112),
    ('978-0-43-970818-0', 'Harry Potter and the Chamber of Secrets','Fantasy','Bloomsbury',          1998, 341);

INSERT INTO book_authors (book_id, author_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4), (5, 5),
    (6, 6), (7, 7), (8, 8), (9, 1), (10, 2);

INSERT INTO members (name, email, phone, joined_date, expiry_date, status) VALUES
    ('Alice Johnson',   'alice@mail.com',  '555-0101', '2022-01-15', '2025-01-15', 'active'),
    ('Bob Smith',       'bob@mail.com',    '555-0102', '2021-06-01', '2024-06-01', 'active'),
    ('Carol Davis',     'carol@mail.com',  '555-0103', '2023-03-20', '2026-03-20', 'active'),
    ('Dave Wilson',     'dave@mail.com',   '555-0104', '2020-11-10', '2023-11-10', 'expired'),
    ('Eve Martinez',    'eve@mail.com',    '555-0105', '2022-08-05', '2025-08-05', 'active'),
    ('Frank Lee',       'frank@mail.com',  '555-0106', '2023-09-01', '2026-09-01', 'active'),
    ('Grace Taylor',    'grace@mail.com',  '555-0107', '2021-12-15', '2024-12-15', 'suspended');

-- Multiple copies per book
INSERT INTO copies (book_id, barcode, condition, acquired_on, location) VALUES
    (1, 'LIB-001-A', 'good',  '2020-01-10', 'A-01'),
    (1, 'LIB-001-B', 'fair',  '2018-03-15', 'A-01'),
    (2, 'LIB-002-A', 'new',   '2023-06-01', 'B-01'),
    (2, 'LIB-002-B', 'good',  '2021-09-20', 'B-01'),
    (3, 'LIB-003-A', 'good',  '2019-11-05', 'A-02'),
    (4, 'LIB-004-A', 'good',  '2022-02-28', 'A-03'),
    (5, 'LIB-005-A', 'new',   '2023-12-01', 'B-02'),
    (6, 'LIB-006-A', 'good',  '2022-07-15', 'B-03'),
    (7, 'LIB-007-A', 'fair',  '2019-05-20', 'A-04'),
    (8, 'LIB-008-A', 'good',  '2021-03-10', 'B-04'),
    (9, 'LIB-009-A', 'poor',  '2015-01-01', 'A-01'),
    (10,'LIB-010-A', 'new',   '2024-01-15', 'B-01');

INSERT INTO loans (copy_id, member_id, loan_date, due_date, return_date, fine_amount) VALUES
    -- Returned loans
    (1, 1, '2024-01-05', '2024-01-19', '2024-01-18', 0.00),
    (3, 2, '2024-01-10', '2024-01-24', '2024-01-30', 3.00),  -- returned late, $0.50/day
    (5, 3, '2024-02-01', '2024-02-15', '2024-02-14', 0.00),
    (8, 1, '2024-02-20', '2024-03-05', '2024-03-10', 2.50),
    -- Active (on loan)
    (2, 2, '2024-03-01', '2024-03-15', NULL,  0.00),
    (4, 3, '2024-03-10', '2024-03-24', NULL,  0.00),
    (6, 5, '2024-02-01', '2024-02-15', NULL, 12.00),  -- OVERDUE
    (9, 6, '2024-01-20', '2024-02-03', NULL, 25.50),  -- OVERDUE
    (7, 1, '2024-03-15', '2024-03-29', NULL,  0.00);
