-- Databricks notebook source
-- MAGIC %md
-- MAGIC #Retail Sales Data Agent Building in SQL

-- COMMAND ----------

-- MAGIC %md
-- MAGIC In this SQL code, I am working with several tables in the agent.data schema to build a data agent that provides insights into retail sales performance, customer demographics, campaign audiences, and product costs to help optimize marketing and sales strategies.
-- MAGIC
-- MAGIC - The main table is: `agent.data.sales_line`, this is the fact table. We have used it as the main table and connected it to the relevant dimension tables:
-- MAGIC > - customer
-- MAGIC > - product
-- MAGIC > - store
-- MAGIC > - date
-- MAGIC This will be create our conolidated view for our Agent
-- MAGIC - We also have other supporting tables:
-- MAGIC > - campaign_audience
-- MAGIC > - product_cost_greg
-- MAGIC > - mkt_category_month
-- MAGIC > - legacy_reports
-- MAGIC > - legacy_report_figures
-- MAGIC These supporting tables were specifically used on the Data Agent to help with business related questions

-- COMMAND ----------

-- MAGIC %md
-- MAGIC # Data Inspection

-- COMMAND ----------

--- See all tables in the agent.data schema ---
SHOW TABLES IN agent.data;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ###Step 1: Data Exploration and relationship validation

-- COMMAND ----------

-- Understand and identify common keys between tables for joining
SELECT 
    table_schema,
    column_name,
    data_type,
    COUNT(DISTINCT table_name) AS table_count,
    ARRAY_JOIN(COLLECT_LIST(table_name), ', ') AS tables
FROM agent.information_schema.columns
WHERE table_schema != 'information_schema'
GROUP BY table_schema, column_name, data_type
HAVING COUNT(DISTINCT table_name) > 1
ORDER BY table_count DESC, column_name;


-- COMMAND ----------

-- DBTITLE 1,Understand datatypes of all tables
---Understand dtypes of fact sales line---
DESCRIBE TABLE agent.data.sales_line;


-- COMMAND ----------

--- Understand dtypes of fact campaign audience ---
DESCRIBE TABLE agent.data.campaign_audience

-- COMMAND ----------

--- Understand dtypes of dim customer ---
DESCRIBE TABLE agent.data.customer

-- COMMAND ----------

--- Understand dtypes of dim product ---
DESCRIBE TABLE agent.data.product;

-- COMMAND ----------

--- Understand dtypes of dim store ---
DESCRIBE TABLE agent.data.store;

-- COMMAND ----------

--- Understand dtypes of dim date---
DESCRIBE TABLE agent.data.date;

-- COMMAND ----------

--- Understand dtypes of legacy reports ---
DESCRIBE TABLE agent.data.legacy_reports;

-- COMMAND ----------

--- Understand dtypes of legacy report figures ---
DESCRIBE TABLE agent.data.legacy_report_figures;

-- COMMAND ----------

--- Understand dtypes of product cost greg ---
DESCRIBE TABLE agent.data.product_cost_greg;

-- COMMAND ----------

--- Understand dtypes of market category month ---
DESCRIBE TABLE agent.data.mkt_category_month;

-- COMMAND ----------

-- DBTITLE 1,Star Schema analysis
---  Creating temporary table and joining dimension tables to main table fact_sales_line ---

CREATE OR REPLACE VIEW agent.data.retail_sales_view AS

SELECT
    -- Sales information
    s.sales_line_key,
    s.transaction_id,
    s.date_key,
    s.store_key,
    s.customer_key,
    s.product_key,
    s.quantity,
    s.gross_amount,
    s.discount_amount,
    s.discount_funder,
    s.dispensing_fee,
    s.net_amount,

    -- Customer information
    c.tier,
    c.province AS customer_province,
    c.age_band,
    c.is_active,

    -- Product information
    p.product_name,
    p.category,
    p.subcategory,
    p.is_script,
    p.list_price,
    p.fee_band,

    -- Store information
    st.store_name,
    st.province AS store_province,
    st.store_format,

    -- Date information
    d.year,
    d.month,
    d.month_name,
    d.quarter,
    d.day_of_week,
    d.is_weekend,
    d.fiscal_year

FROM agent.data.sales_line s

LEFT JOIN agent.data.customer c
    ON s.customer_key = c.customer_key

LEFT JOIN agent.data.product p
    ON s.product_key = p.product_key

LEFT JOIN agent.data.store st
    ON s.store_key = st.store_key

LEFT JOIN agent.data.date d
    ON s.date_key = d.date_key;


-- COMMAND ----------

--- Test combined data

SELECT *
FROM agent.data.retail_sales_view
LIMIT 10;


-- COMMAND ----------

--- Check row count

SELECT COUNT(*) AS total_records
FROM agent.data.retail_sales_view;


-- COMMAND ----------


SELECT COUNT(*) AS original_records
FROM agent.data.sales_line;


-- COMMAND ----------

-- MAGIC %md
-- MAGIC - The counts of the originall records and the total recors (joined) do not match 
-- MAGIC The total records in the original sales_line table is less than when the tables are joined, a difference of 117k

-- COMMAND ----------

-- DBTITLE 1,Duplicate check
--- Check duplicates on customer_key - finding customers with multiple records
SELECT
    customer_key,
    COUNT(*) AS record_count
FROM agent.data.customer
GROUP BY customer_key
HAVING COUNT(*) > 1
ORDER BY record_count DESC;

-- COMMAND ----------

-- Inspeect customer table's structure
DESCRIBE TABLE agent.data.customer;

-- COMMAND ----------

--- Check how cutomer records are duplicated
SELECT *
FROM agent.data.customer
WHERE customer_key IN (
    SELECT customer_key
    FROM agent.data.customer
    GROUP BY customer_key
    HAVING COUNT(*) > 1
)
ORDER BY customer_key, tier_valid_from;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - The customer dimension table uses a Slowly Changing Dimension (SCD Type 2).
-- MAGIC - It means the database preserves changes in customer information over time instead of simply overwriting the previous information hence I have multiple records for one customer

-- COMMAND ----------

--- Check duplicates in the dimension tables 

SELECT product_key, COUNT(*) AS records
FROM agent.data.product
GROUP BY product_key
HAVING COUNT(*) > 1;

-- COMMAND ----------

SELECT store_key, COUNT(*) AS records
FROM agent.data.store
GROUP BY store_key
HAVING COUNT(*) > 1;

-- COMMAND ----------

SELECT date_key, COUNT(*) AS records
FROM agent.data.date
GROUP BY date_key
HAVING COUNT(*) > 1;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - There are no duplicates in the dimension table

-- COMMAND ----------

-- MAGIC %md
-- MAGIC #Step 2: Data Quality and join validation

-- COMMAND ----------

--- Check whether the original fact table has a unique sales_line key

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT sales_line_key) AS unique_sales_lines,
    COUNT(*) - COUNT(DISTINCT sales_line_key) AS duplicate_keys
FROM agent.data.sales_line;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - `sales_line_key` uniquely identifies each record in the original sales table.
-- MAGIC - We have a reliable starting point for measuring whether our joins multiply records as `total_records` and `unique_sales_lines` match

-- COMMAND ----------

-- DBTITLE 1,Cell 29
-- Re-Check the dimension tables individually

-- Customer
SELECT 'customer' AS dimension_table,
        customer_key AS dim_key, 
        COUNT(*) AS records
FROM agent.data.customer
GROUP BY customer_key
HAVING COUNT(*) > 1

UNION ALL

-- Product
SELECT 'product',
        product_key, 
        COUNT(*)
FROM agent.data.product
GROUP BY product_key
HAVING COUNT(*) > 1

UNION ALL

-- Store
SELECT 'store', 
        store_key, 
        COUNT(*)
FROM agent.data.store
GROUP BY store_key
HAVING COUNT(*) > 1

UNION ALL

-- Date
SELECT 'date', 
        CAST(date_key AS STRING), 
        COUNT(*)
FROM agent.data.date
GROUP BY date_key
HAVING COUNT(*) > 1;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - The customer relationship in the join is responsible for the increase or multiplication in rows as it is a slowly changing dimension (SCD Type2)
-- MAGIC > - this means that the customer table preserves historical changes in customer information.

-- COMMAND ----------

-- Identify which join increases the record count - measure the effect of each join to see how the record count changes after each

WITH base AS (
    SELECT
        sales_line_key,
        customer_key,
        product_key,
        store_key,
        date_key
    FROM agent.data.sales_line
),

customer_join AS (
    SELECT b.*
    FROM base b
    LEFT JOIN agent.data.customer c
        ON b.customer_key = c.customer_key
),

product_join AS (
    SELECT cj.*
    FROM customer_join cj
    LEFT JOIN agent.data.product p
        ON cj.product_key = p.product_key
),

store_join AS (
    SELECT pj.*
    FROM product_join pj
    LEFT JOIN agent.data.store st
        ON pj.store_key = st.store_key
),

date_join AS (
    SELECT sj.*
    FROM store_join sj
    LEFT JOIN agent.data.date d
        ON sj.date_key = d.date_key
)

SELECT
    'Original sales_line' AS stage,
    COUNT(*) AS total_records
FROM base

UNION ALL

SELECT 'After customer join', COUNT(*)
FROM customer_join

UNION ALL

SELECT 'After product join', COUNT(*)
FROM product_join

UNION ALL

SELECT 'After store join', COUNT(*)
FROM store_join

UNION ALL

SELECT 'After date join', COUNT(*)
FROM date_join;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC After joining: 
-- MAGIC - The customer join increased the dataset by 117,683 records, if we join on only the customer_key:
-- MAGIC > - one customer record could likely be read two or three times, the inflated records could also inflate revenue and transcation counts

-- COMMAND ----------

-- Inspect the date table and establish its actual date column
DESCRIBE TABLE agent.data.date;

-- COMMAND ----------

-- Check if date has unique dates
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT date_key) AS unique_dates,
    COUNT(*) - COUNT(DISTINCT date_key) AS duplicate_dates,
    COUNT_IF(date_key IS NULL) AS null_dates
FROM agent.data.date;

-- COMMAND ----------

-- Check product dimension uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_key) AS unique_products,
    COUNT(*) - COUNT(DISTINCT product_key) AS duplicate_keys,
    COUNT_IF(product_key IS NULL) AS null_keys

FROM agent.data.product;

-- COMMAND ----------

-- Check store dimension uniqueness

SELECT
    COUNT(*) AS total_records, 
    COUNT(DISTINCT store_key)
        AS unique_stores,
    COUNT(*) - COUNT(DISTINCT store_key)
        AS duplicate_keys,
    COUNT_IF(store_key IS NULL)
        AS null_keys
FROM agent.data.store;

-- COMMAND ----------

-- Check sales records with unmatched product keys

SELECT
    COUNT(*) AS unmatched_sales_records

FROM agent.data.sales_line s

LEFT JOIN agent.data.product p
    ON s.product_key = p.product_key

WHERE p.product_key IS NULL;

-- COMMAND ----------

-- Check sales records with unmatched store keys

SELECT
    COUNT(*) AS unmatched_sales_records

FROM agent.data.sales_line s

LEFT JOIN agent.data.store st
    ON s.store_key = st.store_key

WHERE st.store_key IS NULL;

-- COMMAND ----------

-- Check sales records with unmatched date keys

SELECT
    COUNT(*) AS unmatched_sales_records

FROM agent.data.sales_line s

LEFT JOIN agent.data.date d
    ON s.date_key = d.date_key

WHERE d.date_key IS NULL;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - sales relationship with Products, Date and Store has 0 unmatched records

-- COMMAND ----------

-- Validating customer's table to establish which customer record was valid on the date of each sale

--- 1. Inspect one customer historical validity periods

SELECT
    customer_key,
    tier,
    tier_valid_from,
    tier_valid_to,
    is_current_tier

FROM agent.data.customer

WHERE customer_key = 'C000008'

ORDER BY tier_valid_from;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - The`is_current_tier` results mean that the customer changed tiers over time.
-- MAGIC - Instead of overwriting the original Blue tier when the customer moved to Silver, the database preserved the history.

-- COMMAND ----------



-- COMMAND ----------

-- MAGIC %md
-- MAGIC #Step 3: Join relevant tables correctly - build a consoloidated analytical view
-- MAGIC

-- COMMAND ----------

-- Replacing customer join
---  Creating temporary table and joining dimension tables to main table fact_sales_line ---

CREATE OR REPLACE VIEW agent.data.retail_sales_view AS

SELECT
    -- Sales information
    s.sales_line_key,
    s.transaction_id,
    s.date_key,
    s.store_key,
    s.customer_key,
    s.product_key,
    s.quantity,
    s.gross_amount,
    s.discount_amount,
    s.discount_funder,
    s.dispensing_fee,
    s.net_amount,

    -- Customer information
    c.tier,
    c.province AS customer_province,
    c.age_band,
    c.is_active,

    -- Product information
    p.product_name,
    p.category,
    p.subcategory,
    p.is_script,
    p.list_price,
    p.fee_band,

    -- Store information
    st.store_name,
    st.province AS store_province,
    st.store_format,

    -- Date information
    d.year,
    d.month,
    d.month_name,
    d.quarter,
    d.day_of_week,
    d.is_weekend,
    d.fiscal_year

FROM agent.data.sales_line s

LEFT JOIN agent.data.date d
    ON s.date_key = d.date_key

LEFT JOIN agent.data.customer c -- Replacement
    ON s.customer_key = c.customer_key
    AND d.date_key BETWEEN c.tier_valid_from
                       AND c.tier_valid_to

LEFT JOIN agent.data.product p
    ON s.product_key = p.product_key

LEFT JOIN agent.data.store st
    ON s.store_key = st.store_key;

-- COMMAND ----------

-- Rerun validation
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT sales_line_key) AS unique_sales_lines,
    COUNT(*) - COUNT(DISTINCT sales_line_key) AS duplicate_keys
FROM agent.data.retail_sales_view;

-- COMMAND ----------

SELECT
    COUNT(*) AS unmatched_customer_records
FROM agent.data.retail_sales_view
WHERE customer_key IS NOT NULL
  AND tier IS NULL;

-- COMMAND ----------

-- Check consolidation view
SELECT *
FROM agent.data.retail_sales_view
LIMIT 10;

-- COMMAND ----------

SELECT
    COUNT_IF(product_name IS NULL) AS missing_products,
    COUNT_IF(store_name IS NULL) AS missing_stores,
    COUNT_IF(year IS NULL) AS missing_dates,
    COUNT_IF(tier IS NULL) AS missing_customer_tiers
FROM agent.data.retail_sales_view;

-- COMMAND ----------

-- Inspect the missing customer tiers

SELECT
    COUNT(*) AS total_records,

    COUNT_IF(customer_key IS NULL)
        AS null_customer_keys,

    COUNT_IF(customer_key IS NOT NULL
             AND tier IS NULL)
        AS unmatched_customer_tiers,

    COUNT_IF(tier IS NULL)
        AS total_missing_tiers

FROM agent.data.retail_sales_view;

-- COMMAND ----------


-- Replacing customer join
---  Creating temporary table and joining dimension tables to main table fact_sales_line ---

CREATE OR REPLACE VIEW agent.data.retail_sales_view AS

SELECT
    -- Sales information
    s.sales_line_key,
    s.transaction_id,
    s.date_key,
    s.store_key,
    s.customer_key,
    s.product_key,
    s.quantity,
    s.gross_amount,
    s.discount_amount,
    s.discount_funder,
    s.dispensing_fee,
    s.net_amount,

    -- Customer information
   COALESCE(c.tier, 'Unknown') AS tier, -- Replaced c.tier to handle nulls 
    c.province AS customer_province,
    c.age_band,
    c.is_active,

    -- Product information
    p.product_name,
    p.category,
    p.subcategory,
    p.is_script,
    p.list_price,
    p.fee_band,

    -- Store information
    st.store_name,
    st.province AS store_province,
    st.store_format,

    -- Date information
    d.year,
    d.month,
    d.month_name,
    d.quarter,
    d.day_of_week,
    d.is_weekend,
    d.fiscal_year

FROM agent.data.sales_line s

LEFT JOIN agent.data.date d
    ON s.date_key = d.date_key

LEFT JOIN agent.data.customer c -- Replacement
    ON s.customer_key = c.customer_key
    AND d.date_key BETWEEN c.tier_valid_from
                       AND c.tier_valid_to

LEFT JOIN agent.data.product p
    ON s.product_key = p.product_key

LEFT JOIN agent.data.store st
    ON s.store_key = st.store_key;

-- COMMAND ----------

-- Validate change
SELECT
    tier,
    COUNT(*) AS total_sales_lines
FROM agent.data.retail_sales_view
GROUP BY tier
ORDER BY total_sales_lines DESC;

-- COMMAND ----------

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT sales_line_key) AS unique_sales_lines,
    COUNT_IF(tier IS NULL) AS remaining_null_tiers,
    COUNT_IF(tier = 'Unknown') AS unknown_tiers
FROM agent.data.retail_sales_view;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC #Step 4: Data Aggregation
-- MAGIC

-- COMMAND ----------

-- Business Performance summary
SELECT
    year,
    month_name,
    category,
    store_province,

    SUM(quantity) AS total_quantity,
    ROUND(SUM(gross_amount), 2) AS gross_sales,
    ROUND(SUM(discount_amount), 2) AS total_discounts,
    ROUND(SUM(net_amount), 2) AS net_sales,
    COUNT(DISTINCT transaction_id) AS transactions
FROM agent.data.retail_sales_view

GROUP BY
    year,
    month_name,
    category,
    store_province;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC - The original consolidated view contained 315,182 detailed sales records.
-- MAGIC - The aggregation has summarised those records by:
-- MAGIC > - Year
-- MAGIC > - Month
-- MAGIC > - Product category
-- MAGIC > - Store province,
-- MAGIC
-- MAGIC And calculated:
-- MAGIC - Total quantity sold
-- MAGIC - Gross sales
-- MAGIC - Total discounts
-- MAGIC - Net sales
-- MAGIC - Number of transactions

-- COMMAND ----------



-- COMMAND ----------

-- MAGIC %md
-- MAGIC #Step 5: Data validation and preparation for the agent
-- MAGIC

-- COMMAND ----------

SHOW TABLES IN agent.data;

-- COMMAND ----------

DESCRIBE TABLE agent.data.campaign_audience;

-- COMMAND ----------

-- Check what campaigns and audience groups exist
SELECT
    campaign_name,
    audience_group,
    COUNT(*) AS customers,
    MIN(sent_date) AS first_sent,
    MAX(sent_date) AS last_sent
FROM agent.data.campaign_audience
GROUP BY campaign_name, audience_group
ORDER BY campaign_name, audience_group;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC What do the results mean?
-- MAGIC - Treatment: 2,422 customers received the Wellness Club March activation.
-- MAGIC - Holdout: 1,054 customers were kept out of the campaign. They serve as our comparison group.
-- MAGIC - The NULL sent_date for holdout is expected because they were not sent the campaign.
-- MAGIC
-- MAGIC This is useful because the assessment asks us to establish whether the campaign actually increased customer spending.

-- COMMAND ----------

-- Recheck sales 
DESCRIBE TABLE agent.data.sales_line;

-- COMMAND ----------

-- Check the campaign's sales period
SELECT
    MIN(date_key) AS first_sale,
    MAX(date_key) AS last_sale,
    COUNT(*) AS total_sales_lines
FROM agent.data.sales_line;

-- COMMAND ----------

-- Create consolidated view 
CREATE OR REPLACE VIEW agent.data.campaign_analysis_view AS

SELECT
    c.campaign_name,
    c.audience_group,
    COUNT(DISTINCT c.customer_key) AS customers,
    SUM(s.net_amount) AS total_spending,
    AVG(s.net_amount) AS average_transaction_value

FROM agent.data.campaign_audience c

LEFT JOIN agent.data.sales_line s
    ON c.customer_key = s.customer_key
    AND s.date_key >= DATE '2026-03-02'

GROUP BY
    c.campaign_name,
    c.audience_group;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC #Step 6: Build Data agent
-- MAGIC

-- COMMAND ----------

DESCRIBE TABLE agent.data.product_cost_greg;

DESCRIBE TABLE agent.data.mkt_category_month;

DESCRIBE TABLE agent.data.legacy_reports;

DESCRIBE TABLE agent.data.legacy_report_figures;

DESCRIBE TABLE agent.data.campaign_audience;