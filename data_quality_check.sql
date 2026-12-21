SET @load_id = (SELECT MAX(load_id) FROM bronze.load_audit WHERE status = 'SUCCESS');

SELECT check_name, issue_count, IF(issue_count = 0, 'PASS', 'WARN') AS status
FROM (
    -- ----- bronze -> silver reconciliation (extra bronze rows = duplicates removed) -----
    SELECT 'customers: bronze rows minus silver rows (duplicates removed)' AS check_name,
           (SELECT COUNT(*) FROM bronze.raw_customers WHERE _load_id = @load_id) - (SELECT COUNT(*) FROM silver.customers) AS issue_count
    UNION ALL
    SELECT 'orders: bronze rows minus silver rows (duplicates removed)',
           (SELECT COUNT(*) FROM bronze.raw_orders WHERE _load_id = @load_id) - (SELECT COUNT(*) FROM silver.orders)
    UNION ALL
    SELECT 'order_items: bronze rows minus silver rows (duplicates removed)',
           (SELECT COUNT(*) FROM bronze.raw_order_items WHERE _load_id = @load_id) - (SELECT COUNT(*) FROM silver.order_items)
    UNION ALL
    SELECT 'payments: bronze rows minus silver rows (duplicates removed)',
           (SELECT COUNT(*) FROM bronze.raw_payments WHERE _load_id = @load_id) - (SELECT COUNT(*) FROM silver.payments)

    -- ----- customers -----
    UNION ALL
    SELECT 'customers: missing or invalid email',
           (SELECT COUNT(*) FROM silver.customers WHERE email_is_valid = 0)
    UNION ALL
    SELECT 'customers: country missing or not recognised',
           (SELECT COUNT(*) FROM silver.customers WHERE country IS NULL)

    -- ----- referential integrity -----
    UNION ALL
    SELECT 'orders: customer_id not found in customers',
           (SELECT COUNT(*) FROM silver.orders o
            LEFT JOIN silver.customers c ON c.customer_id = o.customer_id
            WHERE c.customer_id IS NULL)
    UNION ALL
    SELECT 'order_items: order_id not found in orders',
           (SELECT COUNT(*) FROM silver.order_items oi
            LEFT JOIN silver.orders o ON o.order_id = oi.order_id
            WHERE o.order_id IS NULL)
    UNION ALL
    SELECT 'order_items: product_id not found in products',
           (SELECT COUNT(*) FROM silver.order_items oi
            LEFT JOIN silver.products p ON p.product_id = oi.product_id
            WHERE p.product_id IS NULL)
    UNION ALL
    SELECT 'orders: no order lines',
           (SELECT COUNT(*) FROM silver.orders o
            LEFT JOIN silver.order_items oi ON oi.order_id = o.order_id
            WHERE oi.order_id IS NULL)

    -- ----- arithmetic consistency -----
    UNION ALL
    SELECT 'order_items: line_total does not equal quantity x (unit_price - unit_discount)',
           (SELECT COUNT(*) FROM silver.order_items WHERE line_total_is_consistent = 0)
    UNION ALL
    SELECT 'orders: order_total does not equal sum of its lines',
           (SELECT COUNT(*) FROM silver.orders o
            JOIN (SELECT order_id, SUM(line_total) AS s FROM silver.order_items GROUP BY order_id) x
                 ON x.order_id = o.order_id
            WHERE ABS(o.order_total - x.s) >= 0.01)


    -- ----- business rules -----
    UNION ALL
    SELECT 'payments: completed orders with no successful payment',
           (SELECT COUNT(*) FROM silver.orders o
            WHERE o.order_status = 'Completed'
              AND NOT EXISTS (SELECT 1 FROM silver.payments p
                              WHERE p.order_id = o.order_id AND p.payment_status = 'Success'))

    -- ----- gold reconciles to silver -----
    UNION ALL
    SELECT 'gold: fact_sales rows differ from silver order_items',
           ABS((SELECT COUNT(*) FROM gold.fact_sales) - (SELECT COUNT(*) FROM silver.order_items))
    UNION ALL
    SELECT 'gold: net revenue differs from silver order_items (cents)',
           ROUND(ABS((SELECT COALESCE(SUM(net_amount), 0) FROM gold.fact_sales)
                   - (SELECT COALESCE(SUM(line_total), 0) FROM silver.order_items)) * 100)
    UNION ALL
    SELECT 'gold: agg_monthly_sales net revenue differs from fact_sales (cents)',
           ROUND(ABS((SELECT COALESCE(SUM(net_revenue), 0) FROM gold.agg_monthly_sales)
                   - (SELECT COALESCE(SUM(net_amount), 0) FROM gold.fact_sales WHERE is_revenue = 1)) * 100)
) checks
ORDER BY status DESC, check_name;

