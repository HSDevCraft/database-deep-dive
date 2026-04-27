-- =============================================================================
-- Project 02: E-Commerce Database — Schema
-- Database: PostgreSQL 16
-- =============================================================================

CREATE TABLE IF NOT EXISTS categories (
    category_id   SERIAL PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    parent_id     INT REFERENCES categories(category_id),  -- self-referential for subcategories
    description   TEXT
);

CREATE TABLE IF NOT EXISTS products (
    product_id    SERIAL PRIMARY KEY,
    name          VARCHAR(200) NOT NULL,
    sku           VARCHAR(50) UNIQUE NOT NULL,
    category_id   INT REFERENCES categories(category_id),
    price         NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    cost          NUMERIC(10,2) CHECK (cost >= 0),
    stock_qty     INT NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS customers (
    customer_id   SERIAL PRIMARY KEY,
    email         VARCHAR(200) UNIQUE NOT NULL,
    first_name    VARCHAR(100),
    last_name     VARCHAR(100),
    city          VARCHAR(100),
    country       VARCHAR(100) DEFAULT 'US',
    registered_at TIMESTAMP DEFAULT NOW(),
    is_active     BOOLEAN DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS orders (
    order_id      SERIAL PRIMARY KEY,
    customer_id   INT NOT NULL REFERENCES customers(customer_id),
    status        VARCHAR(30) NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','confirmed','processing','shipped','delivered','cancelled','refunded')),
    order_date    TIMESTAMP NOT NULL DEFAULT NOW(),
    total_amount  NUMERIC(12,2) GENERATED ALWAYS AS STORED (0) STORED,  -- computed via trigger
    discount_amt  NUMERIC(10,2) DEFAULT 0,
    shipping_fee  NUMERIC(8,2)  DEFAULT 0,
    notes         TEXT
);

-- Drop the generated column and replace with a regular one (simpler for learning)
ALTER TABLE orders DROP COLUMN IF EXISTS total_amount;
ALTER TABLE orders ADD COLUMN total_amount NUMERIC(12,2) DEFAULT 0;

CREATE TABLE IF NOT EXISTS order_items (
    item_id       SERIAL PRIMARY KEY,
    order_id      INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id    INT NOT NULL REFERENCES products(product_id),
    quantity      INT NOT NULL CHECK (quantity > 0),
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),  -- price at time of order
    discount_pct  NUMERIC(5,2) DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 100)
);

CREATE TABLE IF NOT EXISTS shipments (
    shipment_id   SERIAL PRIMARY KEY,
    order_id      INT NOT NULL REFERENCES orders(order_id),
    carrier       VARCHAR(100),
    tracking_num  VARCHAR(100),
    shipped_at    TIMESTAMP,
    estimated_at  TIMESTAMP,
    delivered_at  TIMESTAMP
);

-- Indexes
CREATE INDEX idx_orders_customer     ON orders(customer_id);
CREATE INDEX idx_orders_date         ON orders(order_date);
CREATE INDEX idx_orders_status       ON orders(status);
CREATE INDEX idx_order_items_order   ON order_items(order_id);
CREATE INDEX idx_order_items_product ON order_items(product_id);
CREATE INDEX idx_products_category   ON products(category_id);
CREATE INDEX idx_customers_country   ON customers(country);

-- Materialized view: customer lifetime value
CREATE MATERIALIZED VIEW IF NOT EXISTS mv_customer_ltv AS
SELECT
    c.customer_id,
    c.email,
    c.first_name || ' ' || c.last_name AS full_name,
    c.country,
    c.registered_at::DATE               AS joined_date,
    COUNT(DISTINCT o.order_id)          AS total_orders,
    COALESCE(SUM(o.total_amount), 0)    AS lifetime_value,
    COALESCE(AVG(o.total_amount), 0)    AS avg_order_value,
    MAX(o.order_date)::DATE             AS last_order_date,
    CURRENT_DATE - MAX(o.order_date)::DATE AS days_since_last_order
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
                   AND o.status NOT IN ('cancelled', 'refunded')
GROUP BY c.customer_id, c.email, c.first_name, c.last_name, c.country, c.registered_at;

CREATE UNIQUE INDEX ON mv_customer_ltv(customer_id);
