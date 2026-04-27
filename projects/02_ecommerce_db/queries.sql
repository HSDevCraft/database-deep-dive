-- =============================================================================
-- Project 02: E-Commerce Database — Business Queries
-- =============================================================================

-- 1. Month-over-month revenue growth
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE AS month,
        SUM(total_amount)                      AS revenue,
        COUNT(*)                               AS order_count
    FROM orders
    WHERE status NOT IN ('cancelled', 'refunded')
    GROUP BY 1
)
SELECT
    month,
    revenue,
    order_count,
    LAG(revenue) OVER (ORDER BY month)     AS prev_month_revenue,
    ROUND(
        100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
              / NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1
    )                                       AS growth_pct
FROM monthly
ORDER BY month;

-- 2. Customer Lifetime Value (CLV) with quintile segmentation
SELECT
    customer_id,
    full_name,
    lifetime_value,
    total_orders,
    ROUND(avg_order_value, 2)               AS avg_order_value,
    days_since_last_order,
    NTILE(5) OVER (ORDER BY lifetime_value) AS ltv_quintile  -- 5=top, 1=lowest
FROM mv_customer_ltv
ORDER BY lifetime_value DESC;

-- 3. RFM Segmentation (Recency, Frequency, Monetary)
WITH rfm_raw AS (
    SELECT
        customer_id,
        CURRENT_DATE - MAX(order_date)::DATE               AS recency_days,
        COUNT(DISTINCT order_id)                           AS frequency,
        SUM(total_amount)                                  AS monetary
    FROM orders
    WHERE status NOT IN ('cancelled', 'refunded')
    GROUP BY customer_id
),
rfm_scored AS (
    SELECT
        customer_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC)  AS r_score,  -- lower recency = higher R
        NTILE(5) OVER (ORDER BY frequency)          AS f_score,
        NTILE(5) OVER (ORDER BY monetary)           AS m_score
    FROM rfm_raw
)
SELECT
    c.first_name || ' ' || c.last_name         AS customer,
    r_score, f_score, m_score,
    (r_score + f_score + m_score)              AS rfm_total,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal'
        WHEN r_score >= 4 AND f_score <= 2 THEN 'New Customers'
        WHEN r_score <= 2 AND f_score >= 4 THEN 'At Risk'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost'
        ELSE 'Potential'
    END                                        AS segment
FROM rfm_scored rs
JOIN customers c ON rs.customer_id = c.customer_id
ORDER BY rfm_total DESC;

-- 4. Product repurchase rate (% of buyers who bought same product again)
WITH product_buyers AS (
    SELECT
        oi.product_id,
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS times_bought
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.status NOT IN ('cancelled', 'refunded')
    GROUP BY oi.product_id, o.customer_id
)
SELECT
    p.name                                   AS product,
    COUNT(DISTINCT pb.customer_id)           AS unique_buyers,
    COUNT(DISTINCT CASE WHEN pb.times_bought > 1 THEN pb.customer_id END) AS repeat_buyers,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN pb.times_bought > 1 THEN pb.customer_id END)
              / NULLIF(COUNT(DISTINCT pb.customer_id), 0), 1
    )                                        AS repurchase_rate_pct
FROM product_buyers pb
JOIN products p ON pb.product_id = p.product_id
GROUP BY p.product_id, p.name
ORDER BY repurchase_rate_pct DESC;

-- 5. Cohort retention: % of monthly cohort still ordering in subsequent months
WITH cohorts AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM orders
    GROUP BY customer_id
),
cohort_activity AS (
    SELECT
        ch.cohort_month,
        DATE_TRUNC('month', o.order_date)::DATE     AS activity_month,
        COUNT(DISTINCT o.customer_id)               AS active_customers
    FROM orders o
    JOIN cohorts ch ON o.customer_id = ch.customer_id
    WHERE o.status NOT IN ('cancelled', 'refunded')
    GROUP BY 1, 2
),
cohort_sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size FROM cohorts GROUP BY 1
)
SELECT
    ca.cohort_month,
    cs.cohort_size,
    ca.activity_month,
    EXTRACT(MONTH FROM AGE(ca.activity_month, ca.cohort_month))::INT AS months_after,
    ca.active_customers,
    ROUND(100.0 * ca.active_customers / cs.cohort_size, 1)           AS retention_pct
FROM cohort_activity ca
JOIN cohort_sizes cs ON ca.cohort_month = cs.cohort_month
ORDER BY ca.cohort_month, ca.activity_month;

-- 6. Top 3 products per category by revenue
SELECT category_name, product_name, revenue, category_rank
FROM (
    SELECT
        cat.name                                   AS category_name,
        p.name                                     AS product_name,
        SUM(oi.quantity * oi.unit_price)           AS revenue,
        DENSE_RANK() OVER (
            PARTITION BY cat.category_id
            ORDER BY SUM(oi.quantity * oi.unit_price) DESC
        )                                          AS category_rank
    FROM order_items oi
    JOIN products p  ON oi.product_id = p.product_id
    JOIN categories cat ON p.category_id = cat.category_id
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.status NOT IN ('cancelled', 'refunded')
    GROUP BY cat.category_id, cat.name, p.product_id, p.name
) ranked
WHERE category_rank <= 3
ORDER BY category_name, category_rank;

-- 7. Revenue by country and product category (ROLLUP for subtotals)
SELECT
    COALESCE(c.country, 'ALL COUNTRIES')       AS country,
    COALESCE(cat.name,  'ALL CATEGORIES')      AS category,
    SUM(oi.quantity * oi.unit_price)           AS revenue
FROM order_items oi
JOIN orders o    ON oi.order_id    = o.order_id
JOIN customers c ON o.customer_id  = c.customer_id
JOIN products p  ON oi.product_id  = p.product_id
JOIN categories cat ON p.category_id = cat.category_id
WHERE o.status NOT IN ('cancelled', 'refunded')
GROUP BY ROLLUP(c.country, cat.name)
ORDER BY country, category;

-- 8. Average order value by month + 3-month moving average
WITH monthly_aov AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE AS month,
        ROUND(AVG(total_amount), 2)           AS aov
    FROM orders
    WHERE status NOT IN ('cancelled', 'refunded')
    GROUP BY 1
)
SELECT
    month,
    aov,
    ROUND(AVG(aov) OVER (
        ORDER BY month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2)                                     AS aov_3m_moving_avg
FROM monthly_aov
ORDER BY month;

-- 9. Orders funnel by status
SELECT
    status,
    COUNT(*)                                           AS order_count,
    SUM(total_amount)                                  AS total_value,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_orders
FROM orders
GROUP BY status
ORDER BY order_count DESC;

-- 10. Products never ordered (dead inventory)
SELECT p.product_id, p.name, p.sku, p.stock_qty, p.price
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
WHERE oi.product_id IS NULL AND p.is_active = TRUE
ORDER BY p.price DESC;
