# 📦 E-Commerce Supply Chain & SLA Delivery Root-Cause Analysis (MySQL + Power BI)

An end-to-end supply chain analytics and root-cause diagnostic project built on **96,000+ real-world Brazilian e-commerce orders** (Olist dataset). This project engineers a relational ETL pipeline in **Excel Power Query & MySQL**, decomposes order fulfillment into warehouse dispatch vs. carrier transit stages, and surfaces actionable SLA recovery insights through a **2-page interactive Power BI executive dashboard**.

## 📊 Executive Dashboard Preview

### Page 1: Executive Overview (`SLA & Customer Satisfaction Impact`)


*Tracks top-line KPIs (`96K` Delivered Orders, `93.2%` On-Time Delivery Rate, `12.55` Avg Delivery Days, and `R$ 985.63K` Revenue at Risk), monthly peak-season SLA drops (Nov 2017 & Mar 2018), customer review score degradation (`4.29 ★` On-Time vs. `2.27 ★` Delayed), and state-level OTD % performance across Brazil.*

### Page 2: Bottleneck & Root-Cause Diagnostics (`Operational Drill-Down`)


*Decomposes delayed orders via AI-driven drill-down (`São Paulo Sellers` → `Inter-State Routes`), contrasts warehouse dispatch vs. carrier transit lead times across the top 10 delayed states, and maps high-volume seller SLA outliers against a 90% OTD target threshold.*

## 🎯 Business Problem & Objectives

E-commerce marketplaces lose customer retention and repeat GMV when deliveries miss promised Service Level Agreements (SLAs). Rather than treating shipping delays as a single black-box metric, this analysis answers four core operational questions:

1. **What is the true financial and customer satisfaction cost of late deliveries?**

2. **Where in the fulfillment lifecycle do delays originate—seller warehouse dispatch or third-party carrier transit?**

3. **Which geographic corridors (intra-state vs. inter-state) and destination states suffer the steepest SLA failures?**

4. **Which high-volume sellers consistently breach the 90% OTD threshold and require immediate SLA intervention?**

## 🛠️ Tech Stack & Architecture

* **Data Cleaning & ETL:** Microsoft Excel (Power Query) — standardized timestamps, handled nulls across unreviewed/undelivered orders, and validated relational foreign keys.

* **Relational Database & Modeling:** MySQL 8.0 — designed a normalized 6-table relational schema (`orders`, `order_items`, `customers`, `sellers`, `products`, `order_reviews`), indexed join keys, and built an analytical master view (`vw_supply_chain_master`) using **CTEs, `DATEDIFF`, and conditional `CASE` logic**.

* **Business Intelligence & Visualization:** Power BI Desktop — engineered custom **DAX measures**, geographic state mapping, AI Decomposition Trees, and interactive cross-filtering.

```
[Raw CSVs (6 Tables)] ──▶ [Excel Power Query Cleaning] ──▶ [MySQL Relational Schema & Analytical View] ──▶ [Power BI 2-Page Interactive Dashboard]

```

## 🔍 Key Analytical Findings & Business Recommendations

| Finding | Data Evidence | Actionable Recommendation | 
| ----- | ----- | ----- | 
| **1. Late Deliveries Cut Ratings in Half** | On-Time orders average **4.29 / 5.0 stars**, whereas Delayed orders plummet to **2.27 / 5.0 stars** (`-47%` satisfaction drop), putting **R\$ 985.63K** in order value at churn risk. | Trigger automated proactive delay alerts and instant shipping-fee vouchers when carrier tracking exceeds 80% of promised SLA window. | 
| **2. Carrier Transit Drives \~80% of Lead Time** | Across the top 10 delayed states (e.g., `CE`, `BA`, `PE`), carrier transit accounts for **12–18 days** (\~80–85% of total lead time), compared to just **2–3 days** for warehouse dispatch. | Negotiate regional air-freight / multi-carrier linehaul contracts for North & Northeast corridors instead of relying solely on ground haulage from SP. | 
| **3. Inter-State Shipments from SP Are the #1 Bottleneck** | Out of **6,531** delayed orders, **5,014 (76.8%)** originate from São Paulo (`SP`) sellers—and **3,587** of those are **Inter-State** shipments. | Establish regional forward-stocking micro-fulfillment hubs in Northeast Brazil (`BA`/`PE`) for top-selling SKUs originating from SP. | 
| **4. Peak Season Volume Spikes Break SLAs** | Order surges in **November 2017** (Black Friday) and **March 2018** caused OTD % to plunge from **\~96% down to 81%–87%**. | Implement dynamic SLA buffer padding (+2–3 business days on checkout estimates) and pre-book carrier capacity during Q4 promotional peaks. | 

## 🧮 Key SQL & DAX Logic

### Analytical SQL View (`sql/02_analytical_views.sql`)

```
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
)
SELECT 
    o.order_id,
    DATE(o.order_purchase_timestamp) AS order_date,
    c.customer_state,
    s.seller_state,
    CASE WHEN c.customer_state = s.seller_state THEN 'Intra-State' ELSE 'Inter-State' END AS route_type,
    DATEDIFF(o.order_delivered_carrier_date, o.order_approved_at) AS dispatch_days,
    DATEDIFF(o.order_delivered_customer_date, o.order_delivered_carrier_date) AS transit_days,
    DATEDIFF(o.order_delivered_customer_date, o.order_purchase_timestamp) AS total_delivery_days,
    CASE 
        WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN 'On-Time'
        ELSE 'Delayed'
    END AS delivery_status,
    f.total_order_value,
    r.review_score
FROM olist_orders o
JOIN order_financials f ON o.order_id = f.order_id
LEFT JOIN olist_customers c ON o.customer_id = c.customer_id
LEFT JOIN olist_order_items oi ON o.order_id = oi.order_id AND oi.order_item_id = 1
LEFT JOIN olist_sellers s ON oi.seller_id = s.seller_id
LEFT JOIN olist_order_reviews r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;

```

### Core Power BI DAX Measures

```
Total Orders = DISTINCTCOUNT('tbl_supply_chain_master'[order_id])

Delayed Orders = CALCULATE([Total Orders], 'tbl_supply_chain_master'[delivery_status] = "Delayed")

OTD % = DIVIDE(CALCULATE([Total Orders], 'tbl_supply_chain_master'[delivery_status] = "On-Time"), [Total Orders], 0)

Avg Total Delivery Days = AVERAGE('tbl_supply_chain_master'[total_delivery_days])

Revenue at Risk = CALCULATE(SUM('tbl_supply_chain_master'[total_order_value]), 'tbl_supply_chain_master'[delivery_status] = "Delayed")

```

## 📁 Repository Structure

```
├── assets/
│   ├── page1_executive_overview.png       # Screenshot of Power BI Page 1
│   └── page2_bottleneck_diagnostics.png   # Screenshot of Power BI Page 2
├── dashboard/
│   └── SupplyChain_SLA_Analytics.pbix     # Interactive Power BI Dashboard file
├── sql/
│   ├── 01_schema_and_load.sql             # MySQL table definitions & CSV import script
│   └── 02_analytical_views.sql            # CTE master view & KPI summary queries
└── README.md

```

## 🚀 How to Reproduce

1. Clone this repository:

   ```
   git clone https://github.com/YOUR_USERNAME/olist-supply-chain-sla-analytics.git
   
   ```

2. Download the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and run `sql/01_schema_and_load.sql` followed by `sql/02_analytical_views.sql` in **MySQL Workbench**.

3. Open `dashboard/SupplyChain_SLA_Analytics.pbix` in **Power BI Desktop**, update the MySQL connection credentials (`Transform data → Data source settings`), and click **Refresh**.

## 👤 Author

**Sanidhya Priyadarshi Swain**

Data Analyst | SQL • Power BI • Python • Excel

📍 Hyderabad, Telangana | 🔗 [LinkedIn](https://www.linkedin.com/in/sanidhya-swain) | 📧 sanidhyaswain22@gmail.com
