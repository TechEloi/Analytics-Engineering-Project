-- GOLD LAYER: Business-ready star schema + aggregate
-- Dimension: dim_date,dim_customer,dim_product
-- Fact: Fact_sales (one row per order line)
-- Mart agg_monthly_sales,aggr_product_montly,
-- agg_customer_summary,agg_payment_montly
-- revenue order 
-- net_amount
-- AOV = net revenue / number of revenue orders

USE gold;

-- The Reference Table 
SET @as_of=(SELECT MAX(order_date) FROM silver.orders);

-- DIMENSIONS --- 
CREATE TABLE IF NOT EXISTS dim_date(
date_key INT PRIMARY KEY,    -- YYMMDD
full_date DATE NOT NULL UNIQUE,
year_num SMALLINT NOT NULL,
quarter_num TINYINT NOT NULL,
month_num TINYINT NOT NULL,
month_name VARCHAR (20) NOT NULL,
month_label CHAR(7) NOT NULL,
day_name VARCHAR (10) NOT NULL,
is_weekend TINYINT(1) NOT NULL
);


-- build a calender for 2024-01-01 to 2026-12-31 using 0-9 digit helper

DROP TABLE IF EXISTS tmp_digits;
CREATE TABLE tmp_digits(d TINYINT PRIMARY KEY);
INSERT INTO tmp_digits VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);

TRUNCATE TABLE dim_date;
INSERT INTO dim_date
SELECT
CAST(DATE_FORMAT(dt,'%Y%m%d') AS UNSIGNED),
dt,
YEAR(dt),
quarter(dt),
MONTH(dt),
monthname(dt),
DATE_FORMAT(dt,'%Y-%m'),
DAYNAME(dt),
CASE WHEN DAYOFWEEK(dt) IN(1,7) THEN 1 ELSE 0 END
FROM(
SELECT DATE ('2024-01-01') + INTERVAL n DAY  AS dt
FROM( 
SELECT a.d+b.d*10+c.d*100+ e.d*1000 AS n
FROM tmp_digits a
CROSS JOIN tmp_digits b
CROSS JOIN tmp_digits c 
CROSS JOIN tmp_digits e
) nums 
WHERE  n< 1096
)days;

DROP TABLE tmp_digits;

CREATE TABLE IF NOT EXISTS dim_customer(
customer_id INT PRIMARY KEY,
full_name VARCHAR(201) NOT NULL,
email VARCHAR(255) NULL,
country VARCHAR(100) NULL,
signup_date DATE  NOT NULL,
acquisition_channel VARCHAR(50) NOT NULL);

TRUNCATE TABLE dim_customer;
INSERT INTO dim_customer
SELECT customer_id,full_name,email,country,signup_date,acquisition_channel
FROM silver.customers;


CREATE TABLE IF NOT EXISTS dim_products( 
product_id INT PRIMARY KEY,
product_name VARCHAR(255) NOT NULL,
Category VARCHAR(100) NOT NULL,
list_price DECIMAL(10,2) NOT NULL
);

TRUNCATE TABLE dim_products;
INSERT INTO dim_products
SELECT product_id,product_name,category,list_price
FROM silver.products;


-- FACT TABLE --
CREATE TABLE IF NOT EXISTS fact_sales
(order_item_id INT PRIMARY KEY,
order_id INT NOT NULL,
customer_id INT NOT NULL,
product_id INT NOT NULL,
date_key INT NOT NULL,
order_date DATE NOT NULL,
order_status VARCHAR(20) NOT NULL,
sales_channel VARCHAR(50) NOT NULL,
quantity INT NOT NULL,
gross_amount DECIMAL(12,2) NOT NULL, -- quantity * unit_price
discount_amount DECIMAL(12,2) NOT NULL,  -- quantity * unit_discount
net_amount DECIMAL(12,2) NOT NULL, -- line_total
is_revenue TINYINT(1) NOT NULL,
INDEX idx_fact_sales_date (date_key),
INDEX idx_fact_sales_customer(customer_id),
INDEX idx_fact_sales_product(product_id)
);

TRUNCATE TABLE fact_sales;

INSERT INTO fact_sales
SELECT
oi.order_item_id,
oi.order_id,
o.customer_id,
oi.product_id,
CAST(DATE_FORMAT(o.order_date,'%Y%m%d') AS unsigned),
o.order_date,
o.order_status,
o.sales_channel,
oi.quantity,
oi.quantity * oi.unit_price,
oi.quantity * oi.unit_discount,
oi.line_total,
CASE WHEN o.order_status IN ('completed','shipped') THEN 1 ELSE 0 END
 FROM silver.order_items oi
 JOIN silver.orders o ON o.order_id =oi.order_id;
 
 
 -- MART: Monthly Sales KPIs
 
 CREATE TABLE IF NOT EXISTS agg_monthly_sales(
 month_label CHAR(7) PRIMARY KEY,
 total_orders INT NOT NULL,
 revenue_orders INT NOT NULL,
 cancelled_orders INT NOT NULL,
 returned_orders INT NOT NULL,
 return_rate_pct DECIMAL(5,2) NOT NULL,
 unit_sold INT NOT NULL,
 gross_revenue DECIMAL(14,2) NOT NULL,
 discounts DECIMAL (14,2) NOT NULL,
 net_revenue DECIMAL (14,2) NOT NULL,
 avg_order_value DECIMAL (12,2) NULL);
 
 
 TRUNCATE TABLE agg_monthly_sales;
 INSERT INTO agg_monthly_sales
 SELECT
 d.month_label,
 COUNT(DISTINCT f.order_id),
 COUNT(DISTINCT CASE WHEN f.is_revenue =1 THEN f.order_id END),
 COUNT(DISTINCT CASE WHEN f.order_status = 'Cancelled' THEN f.order_id END),
 COUNT( DISTINCT CASE WHEN f.order_status = 'Returned' THEN f.order_id END),
 ROUND(100*COUNT(DISTINCT CASE WHEN f.order_status = 'Returned' THEN f.order_id END)/
 NULLIF(COUNT(DISTINCT f.order_id),0),2),
 coalesce(SUM(CASE WHEN F.is_revenue =1 THEN f.quantity END),0),
 ROUND(COALESCE( SUM(CASE WHEN f.is_revenue =1 THEN f.gross_amount END),0),2),
 ROUND( COALESCE(SUM(CASE WHEN f.is_revenue =1 THEN f.discount_amount END),0),2),
 ROUND( COALESCE(SUM(CASE WHEN f.is_revenue =1 THEN f.net_amount END),0),2),
 ROUND(SUM(CASE WHEN f.is_revenue =1 THEN f.net_amount END)
 / NULLIF(COUNT(DISTINCT CASE WHEN f.is_revenue= 1 THEN f.order_id END),0),2)
 FROM fact_sales f
 JOIN dim_date d ON d.date_key = f.date_key
 GROUP BY d.month_label;
 
 SELECT * FROM agg_monthly_sales;
 
 
 -- MART : Product Performance by Month 
 
 CREATE TABLE IF NOT EXISTS agg_product_monthly(
 month_label CHAR(7) NOT NULL,
 product_id INT NOT NULL,
 product_name VARCHAR(255) NOT NULL,
 category VARCHAR( 100) NOT NULL,
 unit_sold INT NOT NULL,
 net_revenue DECIMAL (14,2) NOT NULL,
 PRIMARY KEY(month_label,product_id));
 
 
TRUNCATE TABLE agg_product_monthly;
INSERT INTO agg_product_monthly
SELECT
d.month_label,
p.product_id,
p.product_name,
p.category,
SUM(f.quantity),
ROUND(SUM(f.net_amount),2)
FROM fact_sales f
join dim_date d   ON d.date_key = f.date_key
JOIN dim_products p ON p.product_id =f.product_id
WHERE f.is_revenue =1 
GROUP BY d.month_label,
p.product_id,
p.product_name,
p.category;

-- ----- MART : Payment health by month and method -----

CREATE TABLE IF NOT EXISTS agg_payment_monthly(
month_label CHAR(7) NOT NULL,
payment_method VARCHAR(50) NOT NULL,
attempts INT NOT NULL,
successful INT NOT NULL,
failed INT NOT NULL,
refunded INT NOT NULL,
success_rate_pct DECIMAL (5,2) NOT NULL,
collected_amount DECIMAL (14,2) NOT NULL,
PRIMARY KEY (month_label,payment_method));

TRUNCATE TABLE agg_payment_monthly;
INSERT INTO agg_payment_monthly
SELECT
DATE_FORMAT(p.payment_ts,'%Y-%m'),
p.payment_method,
COUNT(*),
SUM(p.payment_status ='success'),
sum(p.payment_status = 'Failed'),
SUM(p.payment_status = 'Refunded'),
ROUND(100 * SUM(p.payment_status ='success')/ COUNT(*),2),
ROUND(COALESCE(SUM(CASE WHEN p.payment_status = 'Success' THEN p.amount END),0),2)
FROM silver.payments p
GROUP BY DATE_FORMAT(p.payment_ts,'%Y-%m'), p.payment_method;


-- TO 10 products by all-time net revenue
SELECT product_name , category,
SUM(unit_sold) AS unit_sold,
ROUND(SUM(net_revenue),2) AS net_revenue
FROM agg_product_monthly
GROUP BY product_name, category
ORDER BY net_revenue DESC;

















 
 

















