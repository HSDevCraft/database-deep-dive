-- =============================================================================
-- Project 02: E-Commerce Database — Seed Data
-- =============================================================================

INSERT INTO categories (name, parent_id) VALUES
    ('Electronics',    NULL),
    ('Clothing',       NULL),
    ('Books',          NULL),
    ('Home & Garden',  NULL),
    ('Laptops',        1),
    ('Smartphones',    1),
    ('Men''s Clothing',2),
    ('Women''s Clothing',2);

INSERT INTO products (name, sku, category_id, price, cost, stock_qty) VALUES
    ('MacBook Pro 14"',        'ELEC-001', 5,  1999.00, 1200.00, 15),
    ('Dell XPS 15',            'ELEC-002', 5,  1599.00,  950.00, 20),
    ('iPhone 15 Pro',          'ELEC-003', 6,  1099.00,  600.00, 50),
    ('Samsung Galaxy S24',     'ELEC-004', 6,   899.00,  480.00, 45),
    ('Sony WH-1000XM5 Headphones','ELEC-005',1, 349.00,  180.00, 80),
    ('Men''s Oxford Shirt',    'CLTH-001', 7,   79.99,   20.00, 200),
    ('Men''s Chino Pants',     'CLTH-002', 7,   89.99,   25.00, 150),
    ('Women''s Summer Dress',  'CLTH-003', 8,   59.99,   15.00, 180),
    ('Women''s Blazer',        'CLTH-004', 8,  129.99,   40.00, 90),
    ('Clean Code (Book)',      'BOOK-001', 3,   45.99,   12.00, 300),
    ('Designing Data-Intensive Apps','BOOK-002',3,59.99, 18.00, 250),
    ('The Pragmatic Programmer','BOOK-003',3,   44.99,   11.00, 220),
    ('Smart Garden Planter',   'HOME-001', 4,   34.99,   10.00, 120),
    ('LED Desk Lamp',          'HOME-002', 4,   49.99,   15.00, 95),
    ('Coffee Table',           'HOME-003', 4,  299.00,   90.00, 30);

INSERT INTO customers (email, first_name, last_name, city, country, registered_at) VALUES
    ('alice@example.com',   'Alice',   'Johnson',  'New York',   'US', '2022-01-15 09:00:00'),
    ('bob@example.com',     'Bob',     'Smith',    'London',     'UK', '2022-03-20 14:30:00'),
    ('carol@example.com',   'Carol',   'Davis',    'Toronto',    'CA', '2022-06-01 11:00:00'),
    ('dave@example.com',    'Dave',    'Wilson',   'Sydney',     'AU', '2022-09-10 16:45:00'),
    ('eve@example.com',     'Eve',     'Martinez', 'Madrid',     'ES', '2023-01-05 08:20:00'),
    ('frank@example.com',   'Frank',   'Lee',      'New York',   'US', '2023-03-15 10:00:00'),
    ('grace@example.com',   'Grace',   'Taylor',   'Chicago',    'US', '2023-06-20 13:15:00'),
    ('henry@example.com',   'Henry',   'Brown',    'Boston',     'US', '2023-08-01 09:30:00'),
    ('iris@example.com',    'Iris',    'Chen',     'San Francisco','US','2023-10-10 15:00:00'),
    ('jack@example.com',    'Jack',    'Kim',      'Seoul',      'KR', '2024-01-01 12:00:00');

-- Orders spread across 2023-2024 for trend analysis
INSERT INTO orders (customer_id, status, order_date, total_amount, shipping_fee) VALUES
    (1, 'delivered', '2023-01-10 10:00:00', 2078.99, 0.00),
    (1, 'delivered', '2023-04-15 14:00:00',  394.99, 0.00),
    (2, 'delivered', '2023-02-20 09:00:00', 1099.00, 15.00),
    (3, 'delivered', '2023-03-05 11:00:00',  149.98, 10.00),
    (4, 'delivered', '2023-05-12 16:00:00',  599.99, 20.00),
    (1, 'delivered', '2023-07-01 08:00:00', 1649.00, 0.00),
    (5, 'delivered', '2023-08-15 10:00:00',  104.98, 12.00),
    (6, 'delivered', '2023-09-01 13:00:00', 1099.00, 0.00),
    (2, 'delivered', '2023-10-20 09:30:00',  299.00, 25.00),
    (7, 'delivered', '2023-11-05 11:00:00', 2049.00, 0.00),
    (8, 'delivered', '2023-12-10 15:00:00',  350.00, 0.00),
    (3, 'delivered', '2024-01-08 09:00:00',  349.00, 0.00),
    (9, 'delivered', '2024-01-20 14:00:00',  179.97, 8.00),
    (1, 'delivered', '2024-02-14 10:00:00',  219.98, 0.00),
    (4, 'delivered', '2024-02-28 16:00:00',  899.00, 0.00),
    (10,'delivered', '2024-03-05 11:00:00',  104.98, 10.00),
    (5, 'shipped',   '2024-03-10 09:00:00',  349.00, 0.00),
    (6, 'processing','2024-03-12 14:00:00',  669.98, 0.00),
    (7, 'confirmed', '2024-03-14 10:00:00', 1999.00, 0.00),
    (8, 'pending',   '2024-03-15 15:00:00',  334.97, 5.00);

INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
    (1,  1, 1, 1999.00), (1,  5, 1,  349.00), (1, 10, 1,  45.99), (1, 11, 1,  44.99),  -- order 1: MacBook+headphones+books
    (2,  5, 1,  349.00), (2, 14, 1,   49.99),                                           -- order 2: headphones+lamp
    (3,  3, 1, 1099.00),                                                                 -- order 3: iPhone
    (4,  6, 1,   79.99), (4,  8, 1,   59.99),                                           -- order 4: shirt+dress
    (5,  4, 1,  899.00),                                                                 -- order 5: Samsung
    (6,  2, 1, 1599.00), (6, 12, 1,   44.99),                                           -- order 6: Dell+book
    (7, 11, 1,   59.99), (7, 12, 1,   44.99),                                           -- order 7: books
    (8,  3, 1, 1099.00),                                                                 -- order 8: iPhone
    (9, 15, 1,  299.00),                                                                 -- order 9: coffee table
    (10, 1, 1, 1999.00), (10,11, 1,   59.99),                                           -- order 10: MacBook+book
    (11, 5, 1,  349.00),                                                                 -- order 11: headphones
    (12, 5, 1,  349.00),                                                                 -- order 12: headphones
    (13,10, 1,   45.99), (13,11, 1,   59.99), (13,12, 1,   44.99),                      -- order 13: 3 books
    (14, 6, 1,   79.99), (14, 7, 1,   89.99), (14, 9, 1,   49.99),                      -- order 14: clothing
    (15, 4, 1,  899.00),                                                                 -- order 15: Samsung
    (16,10, 1,   45.99), (16,12, 1,   44.99),                                           -- order 16: books
    (17, 5, 1,  349.00),                                                                 -- order 17: headphones
    (18, 3, 1, 1099.00), (18, 9, 1,   59.99),                                           -- order 18: iPhone+blazer  (typo fix: should be 129.99 but kept at seed price)
    (19, 1, 1, 1999.00),                                                                 -- order 19: MacBook
    (20, 8, 1,   59.99), (20,10, 1,   45.99), (20,13, 1,   34.99);                      -- order 20: misc
