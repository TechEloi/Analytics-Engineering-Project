-- SILVER : cleaned , typed, de-duplicated, conformed tables
-- cleaning rules 
-- trim whitespaces , cast text to proper types (INT,DECIMAL, DATE , DATETIME)
-- empty or blank become null
-- stardardize country names and casing
-- de-duplicate 
-- flag

USE silver;

SET @load_id =(SELECT MAX(load_id) FROM bronze.load_audit 
WHERE status  = "SUCCESS");

-- DDL
CREATE TABLE IF NOT EXISTS customers
( customer_id INT PRIMARY KEY,
first_name VARCHAR (100) NOT NULL,
last_name varchar (100) NOT NULL,
full_name VARCHAR(100) NOT NULL,
email VARCHAR (255) NULL,
email_is_valid TINYINT(1) NOT NULL,
country VARCHAR(100) NULL,
signup_date  DATE NOT NULL,
acquisition_channel VARCHAR(50) NOT NULL,
_load_id INT NOT NULL);

ALTER TABLE customers
MODIFY COLUMN email VARCHAR(255);

CREATE TABLE IF NOT EXISTS products(
product_id INT PRIMARY KEY,
product_name VARCHAR(255) NOT NULL,
Category VARCHAR(100) NOT NULL ,
list_price DECIMAL(10,2) NOT NULL,
_load_id INT NOT NULL);

CREATE TABLE IF NOT EXISTS orders(
order_id INT PRIMARY KEY,
customer_id INT NULL,
order_ts DATETIME,
order_date DATE,
order_status VARCHAR(20) NOT NULL,
sales_channel VARCHAR(50) NOT NULL,
order_total DECIMAL(12,2) NOT NULL,
_load_id INT NOT NULL);


CREATE TABLE IF NOT EXISTS order_items(
order_item_id INT PRIMARY KEY,
order_id INT NOT NULL,
product_id INT NOT NULL,
quantity INT NOT NULL,
unit_price DECIMAL(10,2) NOT NULL,
unit_discount DECIMAL(10,2) NOT NULL, -- discount per unit
line_total DECIMAL(12,2) NOT NULL,
line_total_is_consistent TINYINT(1) NOT NULL, -- quantity * (unit_price -   unit_discount)
_load_id INT NOT NULL);

CREATE TABLE IF NOT EXISTS payments(
payment_id INT primary KEY,
order_id INT NOT NULL,
payment_method VARCHAR(50) NOT NULL,
payment_status VARCHAR(20) NOT NULL,
amount DECIMAL(12,2) NOT NULL,
payment_ts DATETIME NOT NULL,
_load_id INT NOT NULL);



-- Cleaning Customers Table 

TRUNCATE TABLE customers;
INSERT INTO customers (customer_id,first_name,last_name,full_name,email,
email_is_valid,country,signup_date,acquisition_channel,_load_id)
SELECT 
CAST(customer_id AS unsigned),
TRIM(first_name),
TRIM(last_name),
CONCAT(trim(first_name),' ',TRIM(last_name)),
NULLIF(LOWER(TRIM(email)),''),
CASE WHEN TRIM(email)REGEXP'^[^@]+@[^@]+\\.[A-Za-z]{2}$' THEN 1 ELSE 0 END, 
CASE UPPER(TRIM(country))
WHEN "NIGERIA" THEN "Nigeria"
WHEN "GHANA" THEN "Ghana"
WHEN "KENYA" THEN "Kenya"
WHEN "SOUTH AFRICA" THEN "South Africa"
WHEN "UNITED KINGDOM" THEN "United Kingdom"
WHEN "UNITED STATES " THEN "United States"
ELSE NULL 
END,
str_to_date(signup_date, '%Y-%m-%d'),
TRIM(acquisition_channel),
_load_id
FROM (SELECT r.*,
ROW_NUMBER() OVER(partition by customer_id ORDER BY _row_id DESC) AS rn
FROM bronze.raw_customers r 
WHERE r._load_id = @load_id)
ranked 
WHERE rn = 1;

-- Cleaning products Table
truncate table products;
INSERT INTO products(product_id,product_name,category,list_price,_load_id)
SELECT
CAST(product_id AS unsigned),
TRIM(product_name),
TRIM(category),
CAST(list_price AS DECIMAL (10,2)),
_load_id
FROM( 
SELECT r.*,
ROW_NUMBER() OVER(partition by product_id ORDER BY _row_id DESC) AS rn
FROM bronze.raw_products r
WHERE r._load_id = @load_id
) ranked WHERE rn = 1;

SELECT * FROM products;


-- Cleaning orders Table 

TRUNCATE TABLE orders;
INSERT INTO orders(order_id,customer_id,order_ts,order_date,order_status,
sales_channel,order_total,_load_id)
SELECT
CAST(order_id AS unsigned),
CAST(customer_id as unsigned),
str_to_date(order_timestamp, '%Y-%m-%d %H:%i:%s'),
DATE(str_to_date(order_timestamp,'%Y-%m-%d %H:%i:%s')),
TRIM(order_status),
TRIM(sales_channel),
CAST(order_total AS DECIMAL(12,2)),
_load_id
FROM(
SELECT r.*,
ROW_NUMBER() OVER(PARTITION BY order_id ORDER BY _row_id DESC) AS rn
FROM bronze.raw_orders r
WHERE r._load_id= @load_id)
ranked WHERE rn=1;


-- cleaning order_items Table
    
  TRUNCATE TABLE order_items;
INSERT INTO order_items (
    order_item_id,
    order_id,
    product_id,
    quantity,
    unit_price,
    unit_discount,
    line_total,
    line_total_is_consistent,
    _load_id
)
SELECT
    CAST(order_item_id AS UNSIGNED),
    CAST(order_id AS UNSIGNED),
    CAST(product_id AS UNSIGNED),
    CAST(quantity AS UNSIGNED),
    CAST(unit_price AS DECIMAL(10,2)),
    CAST(discount_amount AS DECIMAL(10,2)),
    CAST(line_total AS DECIMAL(12,2)),
    CASE
        WHEN ABS(
            CAST(quantity AS UNSIGNED) *
            (CAST(unit_price AS DECIMAL(10,2)) -
             CAST(discount_amount AS DECIMAL(10,2)))
            - CAST(line_total AS DECIMAL(12,2))
        ) < 0.001
        THEN 1
        ELSE 0
    END,
    _load_id
FROM (
    SELECT
        r.*,
        ROW_NUMBER() OVER (
            PARTITION BY order_item_id
            ORDER BY _row_id DESC
        ) AS rn
    FROM bronze.raw_order_items r
    WHERE r._load_id = @load_id
) ranked
WHERE rn = 1;

-- cleaning Payment table

TRUNCATE TABLE payments;
INSERT INTO payments (payment_id,order_id,payment_method,
payment_status,amount, payment_ts,_load_id)
SELECT 
CAST(payment_id AS unsigned),
CAST(order_id  AS unsigned),
TRIM(payment_method),
TRIM(payment_status),
CAST(amount AS DECIMAL(10,2)),
str_to_date(payment_timestamp,'%Y-%m-%d %H:%i:%s'),
_load_id
FROM (
SELECT r.*,
ROW_NUMBER()OVER(PARTITION BY payment_id ORDER BY _row_id DESC) AS rn
FROM bronze.raw_payments r
WHERE r._load_id = @load_id)
ranked
WHERE rn =1;

SELECT * FROM silver.orders;





