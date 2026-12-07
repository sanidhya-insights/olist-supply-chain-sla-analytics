-- ============================================================================
-- PROJECT: E-Commerce Supply Chain & SLA Delivery Root-Cause Analysis
-- FILE:    01_schema_and_load.sql
-- PURPOSE: Create normalized 6-table MySQL relational schema, define indexes,
--          and bulk-load cleaned Olist e-commerce CSV datasets.
-- ============================================================================

CREATE DATABASE IF NOT EXISTS olist_supply_chain;
USE olist_supply_chain;

SET GLOBAL local_infile = 1;

-- Drop existing tables in dependency-safe order
DROP TABLE IF EXISTS olist_order_reviews;
DROP TABLE IF EXISTS olist_order_items;
DROP TABLE IF EXISTS olist_orders;
DROP TABLE IF EXISTS olist_products;
DROP TABLE IF EXISTS olist_sellers;
DROP TABLE IF EXISTS olist_customers;

-- 1. Customers Dimension Table
CREATE TABLE olist_customers (
    customer_id              VARCHAR(50) PRIMARY KEY,
    customer_unique_id       VARCHAR(50) NOT NULL,
    customer_zip_code_prefix VARCHAR(10),
    customer_city            VARCHAR(100),
    customer_state           CHAR(2)
);

-- 2. Sellers Dimension Table
CREATE TABLE olist_sellers (
    seller_id              VARCHAR(50) PRIMARY KEY,
    seller_zip_code_prefix VARCHAR(10),
    seller_city            VARCHAR(100),
    seller_state           CHAR(2)
);

-- 3. Products Dimension Table
CREATE TABLE olist_products (
    product_id                 VARCHAR(50) PRIMARY KEY,
    product_category_name      VARCHAR(100),
    product_name_lenght        INT,
    product_description_lenght INT,
    product_photos_qty         INT,
    product_weight_g           INT,
    product_length_cm          INT,
    product_height_cm          INT,
    product_width_cm           INT
);

-- 4. Orders Fact Table
CREATE TABLE olist_orders (
    order_id                      VARCHAR(50) PRIMARY KEY,
    customer_id                   VARCHAR(50) NOT NULL,
    order_status                  VARCHAR(30),
    order_purchase_timestamp      DATETIME,
    order_approved_at             DATETIME,
    order_delivered_carrier_date  DATETIME,
    order_delivered_customer_date DATETIME,
    order_estimated_delivery_date DATETIME,
    INDEX idx_customer_id (customer_id),
    INDEX idx_order_status (order_status),
    INDEX idx_purchase_ts (order_purchase_timestamp)
);

-- 5. Order Items Line-Item Fact Table
CREATE TABLE olist_order_items (
    order_id            VARCHAR(50) NOT NULL,
    order_item_id       INT NOT NULL,
    product_id          VARCHAR(50) NOT NULL,
    seller_id           VARCHAR(50) NOT NULL,
    shipping_limit_date DATETIME,
    price               DECIMAL(10, 2),
    freight_value       DECIMAL(10, 2),
    PRIMARY KEY (order_id, order_item_id),
    INDEX idx_product_id (product_id),
    INDEX idx_seller_id (seller_id)
);

-- 6. Order Reviews Table
CREATE TABLE olist_order_reviews (
    review_id               VARCHAR(50) NOT NULL,
    order_id                VARCHAR(50) NOT NULL,
    review_score            INT,
    review_comment_title    VARCHAR(255),
    review_comment_message  TEXT,
    review_creation_date    DATETIME,
    review_answer_timestamp DATETIME,
    INDEX idx_review_order_id (order_id)
);

-- ============================================================================
-- BULK DATA IMPORT (Update file paths to match your local CSV directory)
-- ============================================================================

LOAD DATA LOCAL INFILE 'path/to/olist_customers_dataset.csv'
INTO TABLE olist_customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'path/to/olist_sellers_dataset.csv'
INTO TABLE olist_sellers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'path/to/olist_products_dataset.csv'
INTO TABLE olist_products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(product_id, @cat, @name_len, @desc_len, @photos, @weight, @len, @height, @width)
SET product_category_name      = NULLIF(@cat, ''),
    product_name_lenght        = NULLIF(@name_len, ''),
    product_description_lenght = NULLIF(@desc_len, ''),
    product_photos_qty         = NULLIF(@photos, ''),
    product_weight_g           = NULLIF(@weight, ''),
    product_length_cm          = NULLIF(@len, ''),
    product_height_cm          = NULLIF(@height, ''),
    product_width_cm           = NULLIF(@width, '');

LOAD DATA LOCAL INFILE 'path/to/olist_orders_dataset.csv'
INTO TABLE olist_orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, customer_id, order_status, @purchase_ts, @approved_at, @carrier_dt, @customer_dt, @estimated_dt)
SET order_purchase_timestamp      = NULLIF(@purchase_ts, ''),
    order_approved_at             = NULLIF(@approved_at, ''),
    order_delivered_carrier_date  = NULLIF(@carrier_dt, ''),
    order_delivered_customer_date = NULLIF(@customer_dt, ''),
    order_estimated_delivery_date = NULLIF(@estimated_dt, '');

LOAD DATA LOCAL INFILE 'path/to/olist_order_items_dataset.csv'
INTO TABLE olist_order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE 'path/to/olist_order_reviews_dataset.csv'
INTO TABLE olist_order_reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(review_id, order_id, review_score, @title, @msg, @creation_dt, @answer_ts)
SET review_comment_title    = NULLIF(@title, ''),
    review_comment_message  = NULLIF(@msg, ''),
    review_creation_date    = NULLIF(@creation_dt, ''),
    review_answer_timestamp = NULLIF(@answer_ts, '');