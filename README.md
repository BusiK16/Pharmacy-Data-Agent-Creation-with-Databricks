# Pharmacy Retail Sales – Databricks Genie Data Agent

## Project Overview

This project demonstrates my understanding of building an AI-powered Data Agent using **Databricks Genie and SQL**.

The objective was to explore a given retail pharmacy dataset, understand its structure and relationships, inspect data quality, and prepare multiple tables for a Data Agent capable of answering business-related questions.

The agent is designed to support management teams by allowing them to ask questions about retail performance, customer behaviour, product performance, sales growth, marketing campaigns and historical reporting using natural language.

The project focuses on the process of transforming raw, separate data tables into structured and reliable analytical resources that an AI Data Agent can use to generate business insights.

## Project Objectives

The main objectives were to:

- Inspect and understand multiple tables within the Databricks data schema.
- Identify common columns, primary keys and relationships between tables.
- Investigate data quality and validate dimension table relationships.
- Identify and resolve issues that could cause duplicated records during joins.
- Build a consolidated analytical view using SQL.
- Aggregate sales information into meaningful business metrics.
- Prepare relevant supporting tables as resources for the Genie Data Agent.
- Configure agent instructions and limitations to guide its responses.
- Enable management users to ask business questions and receive data-driven insights.

## Tools and Technologies

- **Databricks:** Data exploration, SQL development and Genie Data Agent.
- **Databricks SQL:** Data inspection, cleaning, validation, joins and aggregation.
- **GitHub:** Project documentation and version control.

## Data Exploration and Preparation

The project started with exploring the available tables in the `agent.data` schema and understanding their structures, data types and relationships.

The main fact table was:

`agent.data.sales_line`

The relevant dimension tables were:

- `agent.data.customer`
- `agent.data.product`
- `agent.data.store`
- `agent.data.date`

Additional supporting tables included:

- `agent.data.campaign_audience`
- `agent.data.product_cost_greg`
- `agent.data.mkt_category_month`
- `agent.data.legacy_reports`
- `agent.data.legacy_report_figures`

### Key Data Challenge: Slowly Changing Dimension (SCD Type 2)

During data exploration, I discovered that the customer dimension contained multiple records for the same `customer_key`.

Further investigation revealed that the table implemented a Slowly Changing Dimension (SCD Type 2), preserving historical customer tier changes through:

- `tier_valid_from`
- `tier_valid_to`
- `is_current_tier`

An initial join using only `customer_key` increased the number of records by 117,683, demonstrating how an incorrect join could inflate sales figures and transaction counts.

To resolve this, I amended the join to match the sales date against the customer's validity period.

This ensured that each sales record was matched to the appropriate historical customer tier rather than multiple customer versions.

## Consolidated Analytical View

After validating the relationships, I created:

`agent.data.retail_sales_view`

This view combines sales information with relevant customer, product, store and date attributes.

It provides a central analytical resource for the Data Agent, reducing the need to repeatedly join the underlying dimension tables.

The view supports analysis of:

- Gross sales and net sales.
- Discounts and quantities sold.
- Customer tiers and demographics.
- Product categories and subcategories.
- Store and provincial performance.
- Calendar and fiscal performance.

I also validated the consolidated view against the original fact table using record counts and distinct sales line keys.

## Data Aggregation

A business performance summary was developed using SQL aggregation.

The data was grouped by:

- Year
- Month
- Product category
- Store province

The following metrics were calculated:

- Total quantity sold.
- Gross sales.
- Total discounts.
- Net sales.
- Number of distinct transactions.

The consolidated view contained 315,182 detailed sales records before aggregation.

## Databricks Genie Data Agent

The final stage involved preparing and configuring a Databricks Genie Data Agent.

The consolidated sales view was used as the primary analytical resource, while supporting tables were added separately to provide additional business context.

The agent was configured with instructions defining its role, relevant data sources, business metrics and limitations.

### Intended Business Use Cases

The agent is designed to support questions from different management teams:

| Management Team | Business Questions |
|---|---|
| Head of Retail | Net sales by category and fiscal period. |
| Wellness Club Manager | Membership numbers and annual customer spending. |
| Merchandise Director | Sales growth by category and store, including price and volume contributions. |
| Head of Retail / Merchandise | Category earnings and reconciliation of sales figures. |
| Marketing | Campaign effectiveness and treatment versus holdout comparisons. |
| Analytics Chapter Lead | Legacy report usage, conflicting definitions and reporting discrepancies. |

## Important Considerations and Limitations

- Customer joins must respect SCD Type 2 validity dates.
- Calendar and 4-4-5 fiscal periods must be distinguished.
- Sales line records must not be confused with distinct transactions.
- Supporting tables must be used according to their grain and relationships.
- Net sales must not be interpreted as profit.
- Campaign spending differences must not automatically be interpreted as campaign impact.
- Business conclusions must be supported by available data, with assumptions and limitations clearly communicated.

## Key Learning Outcomes

This project provided practical experience in:

- Exploring unfamiliar datasets using SQL.
- Understanding fact and dimension tables.
- Identifying data relationships and join keys.
- Understanding Slowly Changing Dimensions (SCD Type 2).
- Preventing row multiplication during joins.
- Validating data quality and record counts.
- Building consolidated analytical views.
- Performing business-oriented SQL aggregations.
- Preparing structured data resources for an AI Data Agent.
- Configuring Genie instructions to support natural-language business analysis.

## Conclusion

This project demonstrates the process of moving from raw relational data to an AI-powered analytical solution.

The main focus was not simply creating an agent, but understanding the data behind it, ensuring that relationships were handled correctly, and preparing reliable analytical resources that allow management teams to ask meaningful business questions and obtain evidence-based insights.
