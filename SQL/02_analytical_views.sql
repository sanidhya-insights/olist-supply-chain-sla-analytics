-- ============================================================================
-- PROJECT: E-Commerce Supply Chain & SLA Delivery Root-Cause Analysis
-- FILE:    02_analytical_views.sql
-- PURPOSE: Engineer the Power BI master view (vw_supply_chain_master) using
--          CTEs and date-diff logic, plus standalone validation queries.
-- ============================================================================

USE olist_supply_chain;

-- ============================================================================
-- 1. MASTER ANALYTICAL VIEW FOR POWER BI
--    Decomposes fulfillment lead times into warehouse dispatch vs. carrier
--    transit stages, flags SLA breaches, and aggregates order financials.
-- ============================================================================
CREATE OR REPLACE VIEW vw_supply_chain_master AS
WITH order_financials AS (
    SELECT 
        order_id,
        COUNT(order_item_id) AS item_count,
        ROUND(SUM(price), 2) AS total_product_value,
        ROUND(SUM(freight_value), 2) AS total_freight_value,
        ROUND(SUM(price + freight_value), 2) AS total_order_value
    FROM olist_order_items
    GROUP BY order_id
),
dedup_reviews AS (
    SELECT 
        order_id,
        ROUND(AVG(review_score), 2) AS review_score
    FROM olist_order_reviews
    GROUP BY order_id
)
SELECT 
    o.order_id,
    DATE(o.order_purchase_timestamp) AS order_date,
    YEAR(o.order_purchase_timestamp) AS order_year,
    MONTH(o.order_purchase_timestamp) AS order_month,
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS year_month_label,
    c.customer_state,
    c.customer_city,
    oi.seller_id,
    s.seller_state,
    COALESCE(p.product_category_name, 'uncategorized') AS category,
    CASE 
        WHEN c.customer_state = s.seller_state THEN 'Intra-State' 
        ELSE 'Inter-State' 
    END AS route_type,
    -- Lead-time stage decomposition (in days)
    GREATEST(DATEDIFF(o.order_delivered_carrier_date, o.order_approved_at), 0) AS dispatch_days,
    GREATEST(DATEDIFF(o.order_delivered_customer_date, o.order_delivered_carrier_date), 0) AS transit_days,
    GREATEST(DATEDIFF(o.order_delivered_customer_date, o.order_purchase_timestamp), 0) AS total_delivery_days,
    DATEDIFF(o.order_estimated_delivery_date, o.order_delivered_customer_date) AS sla_variance_days,
    -- SLA status classification
    CASE 
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN 'On-Time'
        ELSE 'Delayed'
    END AS delivery_status,
    f.item_count,
    f.total_product_value,
    f.total_freight_value,
    f.total_order_value,
    r.review_score
FROM olist_orders o
JOIN order_financials f 
    ON o.order_id = f.order_id
LEFT JOIN olist_customers c 
    ON o.customer_id = c.customer_id
LEFT JOIN olist_order_items oi 
    ON o.order_id = oi.order_id AND oi.order_item_id = 1
LEFT JOIN olist_sellers s 
    ON oi.seller_id = s.seller_id
LEFT JOIN olist_products p 
    ON oi.product_id = p.product_id
LEFT JOIN dedup_reviews r 
    ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

-- ============================================================================
-- 2. EXECUTIVE KPI & ROOT-CAUSE VALIDATION QUERIES
-- ============================================================================

-- Q1: Overall SLA Performance & Revenue at Risk
SELECT 
    COUNT(*) AS total_delivered_orders,
    SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) AS on_time_orders,
    SUM(CASE WHEN delivery_status = 'Delayed' THEN 1 ELSE 0 END) AS delayed_orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) / COUNT(*), 2) AS otd_pct,
    ROUND(AVG(total_delivery_days), 2) AS avg_delivery_days,
    ROUND(SUM(CASE WHEN delivery_status = 'Delayed' THEN total_order_value ELSE 0 END), 2) AS revenue_at_risk
FROM vw_supply_chain_master;

-- Q2: Customer Satisfaction Impact (On-Time vs. Delayed Review Score)
SELECT 
    delivery_status,
    COUNT(*) AS order_count,
    ROUND(AVG(review_score), 2) AS avg_review_score
FROM vw_supply_chain_master
WHERE review_score IS NOT NULL
GROUP BY delivery_status;

-- Q3: Warehouse Dispatch vs. Carrier Transit Bottleneck by Route Type
SELECT 
    route_type,
    COUNT(*) AS orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) / COUNT(*), 2) AS otd_pct,
    ROUND(AVG(dispatch_days), 2) AS avg_dispatch_days,
    ROUND(AVG(transit_days), 2) AS avg_transit_days,
    ROUND(AVG(total_delivery_days), 2) AS avg_total_days
FROM vw_supply_chain_master
GROUP BY route_type;

-- Q4: Top 10 Destination States by Delayed Order Volume
SELECT 
    customer_state,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN delivery_status = 'Delayed' THEN 1 ELSE 0 END) AS delayed_orders,
    ROUND(100.0 * SUM(CASE WHEN delivery_status = 'On-Time' THEN 1 ELSE 0 END) / COUNT(*), 2) AS otd_pct,
    ROUND(AVG(dispatch_days), 2) AS avg_dispatch_days,
    ROUND(AVG(transit_days), 2) AS avg_transit_days
FROM vw_supply_chain_master
GROUP BY customer_state
ORDER BY delayed_orders DESC
LIMIT 10;