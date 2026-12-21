# End to end analytics engineering project
## Goldmine Project 

## Table of content
- Project Overview
- My task has an analytics engineer
- Data source
- Tool used
- Medallion Architecture
   - Bronze Layer
    - Silver Layer
    - Gold Layer
      - Fact and dimension modeling
      - Marts
      - Business queries
- Data Integrity Check

### Project Overview
This an end to end analytics  engineering project on MySQL focused at building medallion architecture. Each Medallion layer
has it own purpose, lands the data in the bronze (raw) layer, clean and transform it in the silver layer, and prepare a model and business-ready queries in the gold layer. A star schema plus KPIs aggregates with data quality checks along the way.

### My task has an analytics engineer
1.Build a medallion pipeline: transformation of  raw tables into reporting tables.

2.Design a data model: fact and dimension tables, a star schema.

3.Write analytics SQL: MySQL queries or views, marts for a metric or report needed.

### Data source
An online retailer selling in six countries across four sales channel, with 800 customers . 20 products in 5 categories, and roughly 5,000 orders from January 2024 to June 2026.

### Tool used
- MySQL

### Medallion Architecture
Medallion architecture is a way of organizing data in a warehouse into layers, usually called bronze, silver, and gold, where data becomes cleaner and more useful at each step.
- Bronze Layer(RAW): Data lands as close to the source as possible, with little or no change. It keeps the full history, including bad or duplicate records, so you can always reprocess or audit it.
- Silver Layer: Data is deduplicated, typed, validated, and standardized, and tables from different sources are joined where that makes sense. This is the trusted, general-purpose layer
- Gold layer: Data is modeled for specific uses, such as fact and dimension tables, aggregated metrics and business queries.

  1.Fact Table:A fact table is the central table in a dimensional model, such as a star schema. It stores the measurable events of a business process, such as sales, orders, clicks, or payments, with one row per event.

  2.Dimension Table:A dimension table holds the descriptive context for the events in a fact table.

  3.Mart Table:A mart table is a table built for a specific business area or team, such as sales, marketing, or finance. It takes the cleaned, conformed data from the silver layer and reshapes it into the metrics and dimensions that team needs, so analysts can answer their questions without rebuilding the business logic themselves.

### Data Integrity checks
Data integrity checks are tests that confirm your data is complete, consistent, and correct after it's loaded and  transformed.
We look at:

- Referential Integrity
- Arithmetic Consistency
- Business rules
- Gold reconciles to silver
  
