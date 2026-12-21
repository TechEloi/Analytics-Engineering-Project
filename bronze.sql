-- STEP 1: CREATE  ONE SCHEMA FOR EACH LAYER, BRONZE, SILVER , GOLD 

CREATE DATABASE IF NOT EXISTS bronze character set utf8mb4 collate utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS silver character set utf8mb4 collate utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS gold character set utf8mb4 collate utf8mb4_unicode_ci;

-- BRONZE SCHEMA 
-- Rules for bronze:
-- every column is stored as a text, exactly has it arrives 
-- every row carrues a lineage column _load_id ,_source_files,_loaded_at
-- append only a new run adds row,it never overwrite olders run

USE bronze;
CREATE TABLE IF NOT EXISTS load_audit (
    load_id INT AUTO_INCREMENT PRIMARY KEY,

    source_name VARCHAR(100) NOT NULL,

    started_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    finished_at DATETIME NULL DEFAULT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'RUNNING',

    CONSTRAINT chk_load_status
        CHECK (status IN ('RUNNING', 'SUCCESS', 'FAILED')),

    INDEX idx_load_status (status),
    INDEX idx_source_started (source_name, started_at)
);

CREATE TABLE IF NOT exists raw_customers
( _row_id INT auto_increment primary key,
_load_id INT NOT NULL,
_source_files VARCHAR(225),
_loaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
customer_id VARCHAR(50),
first_name VARCHAR(50),
last_name VARCHAR(20),
email VARCHAR (255),
country Varchar(255),
signup_date VARCHAR(50),
acquisition_channel VARCHAR(100),
INDEX idx_raw_customers_load(_load_id)
);

CREATE TABLE IF NOT EXISTS raw_products(
 _row_id INT auto_increment primary key,
_load_id INT NOT NULL,
_source_files VARCHAR(225),
_loaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
product_id VARCHAR(50),
product_name VARCHAR(255),
category VARCHAR (100),
list_price VARCHAR(50),
INDEX idx_raw_products_load(_load_id)
);


CREATE TABLE IF NOT EXISTS raw_orders(
 _row_id INT auto_increment primary key,
_load_id INT NOT NULL,
_source_files VARCHAR(225),
_loaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
order_id VARCHAR(50),
customer_id Varchar(50),
order_timestamp varchar(50),
order_status varchar(50),
sales_channel VARCHAR(100),
order_total VARCHAR (50),
INDEX idx_raw_orders_load(_load_id)
);

CREATE TABLE IF NOT EXISTS raw_order_items(
 _row_id INT auto_increment primary key,
_load_id INT NOT NULL,
_source_files VARCHAR(225),
_loaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
order_item_id varchar(50),
order_id varchar(50),
product_id varchar(50),
quantity varchar (50),
unit_price varchar (50),
discount_amount  VARCHAR (50),
line_total varchar(50),
INDEX idx_raw_order_items_load(_load_id)
);

CREATE TABLE IF NOT EXISTS raw_payments(
 _row_id INT auto_increment primary key,
_load_id INT NOT NULL,
_source_files VARCHAR(225),
_loaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
payment_id varchar(50),
order_id varchar(50),
payment_method varchar(100),
payment_status varchar(50),
amount varchar(50),
INDEX idx_raw_payments_load(_load_id)
);

ALTER TABLE raw_payments
ADD payment_timestamp VARCHAR(255);

-- =====================================================
-- BRONZE LOAD : copy the csv files into the raw tables
-- Run from the project root fo the relatives paths to be accessed
-- =====================================================

SET GLOBAL local_infile = 1;

USE bronze;

-- open a load run. every row loaded below would get a run ids
INSERT INTO load_audit(source_name) VALUES ('raw');
SET @load_id = LAST_INSERT_ID();


-- LOAD EACH FILE 

LOAD DATA LOCAL INFILE "C:/Users/GOD/Desktop/raw/customers.csv"  
INTO TABLE raw_customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY""
LINES TERMINATED BY '\n'
IGNORE 1 LINES 
(customer_id,first_name,last_name,email,country,signup_date,acquisition_channel)
SET _load_id = @load_id,_source_files = "customers.csv";


LOAD DATA LOCAL INFILE "C:/Users/GOD/Desktop/raw/products.csv"
INTO TABLE raw_products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY""
LINES TERMINATED BY '\n'
IGNORE 1 LINES 
(product_id,product_name,category,list_price)
SET _load_id = @load_id,_source_files = "products.csv";


LOAD DATA LOCAL INFILE "C:/Users/GOD/Desktop/raw/orders.csv"
INTO TABLE raw_orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY""
LINES TERMINATED BY '\n'
IGNORE 1 LINES 
(order_id,customer_id,order_timestamp,order_status, sales_channel,order_total)
SET _load_id = @load_id,_source_files = "orders.csv";


LOAD DATA LOCAL INFILE "C:/Users/GOD/Desktop/raw/order_items.csv"
INTO TABLE raw_order_items 
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY""
LINES TERMINATED BY '\n'
IGNORE 1 LINES 
(order_item_id,order_id,product_id,quantity,unit_price,discount_amount,line_total)
SET _load_id = @load_id,_source_files = "order_items.csv";

LOAD DATA LOCAL INFILE "C:/Users/GOD/Desktop/raw/payments.csv"
INTO TABLE raw_payments
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY""
LINES TERMINATED BY '\n'
IGNORE 1 LINES 
(payment_id,order_id,payment_method,payment_status,amount,payment_timestamp)
SET _load_id = @load_id,_source_files = "payments.csv";


-- Close the run. Silver only read runs MARKED success
UPDATE load_audit
SET status ='SUCCESS', finished_at = now()
WHERE load_id = @load_id;


SELECT @load_id AS loaded_run_id,
(SELECT COUNT(*) FROM raw_customers WHERE _load_id = @load_id) AS customers,
(SELECT COUNT(*) FROM raw_products WHERE _load_id = @load_id ) AS products,
(SELECT COUNT(*) FROM raw_orders WHERE _load_id = @load_id)  AS orders,
(SELECT COUNT(*) FROM raw_order_items WHERE _load_id = @load_id)  AS order_items,
(SELECT COUNT(*) FROM raw_payments WHERE _load_id = @load_id ) AS payments;


SELECT * FROM load_audit;

SELECT * FROM raw_order_items;


-- CHECK FOR THINGS TO CLEAN
-- VALUES THAT WONT CONVERT
-- order timestamps that don't parse

SELECT _row_id,order_id,order_timestamp
FROM raw_orders
WHERE str_to_date( order_timestamp, "%Y-%m-%d %H:%i:%s") IS NULL;


SELECT _row_id,payment_id,payment_timestamp
FROM raw_payments
WHERE str_to_date( payment_timestamp, "%Y-%m-%d %H:%i:%s") IS NULL;

-- signup dates that don't parse 

SELECT _row_id,customer_id,signup_date
FROM raw_customers
WHERE str_to_date( signup_date, "%Y-%m-%d ") IS NULL;


-- Whole numbers columns that contain decimal and text
SELECT _row_id,order_item_id,quantity
FROM raw_order_items
WHERE quantity NOT REGEXP "^[0-9]+$";

-- BLANKS AND WHITE SPACES

SELECT "customers.email" AS field, count(*) AS blank_rows 
FROM raw_customers WHERE TRIM(email)=''
UNION ALL SELECT "customers.country",count(*) FROM raw_customers
WHERE TRIM(country) = ''
UNION ALL SELECT 'orders.order_status', count(*) FROM raw_orders
WHERE TRIM(order_status)=''
UNION ALL SELECT "payments.payment.method", count(*) FROM raw_payments
WHERE TRIM(payment_method)='';


-- FORMATING AND CATEGORY VALUES 
-- Country spelling in every case variant

SELECT country , COUNT(*) AS customers
FROM raw_customers
GROUP BY country
ORDER BY UPPER(country) , country;



-- DUPLICATE WITHIN LOAD 
-- duplicate order IDS 
SELECT order_id,COUNT(*) as Copies , COUNT(distinct order_total) AS distinct_totals
FROM  raw_orders
WHERE _load_id =(SELECT MAX(load_id) FROM load_audit WHERE status ="SUCCESS")
GROUP BY order_id
HAVING count(*) > 1;


-- DUPLICATE ACROSS ALL LOAD 

SELECT "customers" AS table_name, customer_id AS key_value, COUNT(*) AS copies 
FROM raw_customers
GROUP BY customer_id
HAVING COUNT(*) > 1
UNION ALL SELECT "orders",order_id, COUNT(*) FROM raw_orders
GROUP BY order_id
HAVING count(*) > 1;















