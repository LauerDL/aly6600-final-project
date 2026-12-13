-- fct_order_lines
-- Grain: one row per item line on a customer order (5,011 rows).
-- The customer key is looked up as of the order date (Type 2).

WITH order_lines AS (
    SELECT *
    FROM {{ ref('int_order_lines') }}
)

SELECT
    ol.order_line_key,
    ol.order_id,                -- DD
    ol.payment_method,          -- DD
    ol.order_status,            -- DD
    dt.date_key,
    cst.customer_key,
    rst.restaurant_key,
    drv.driver_key,
    itm.item_key,
    ol.order_datetime,
    ol.quantity,
    ol.unit_price,
    ol.line_total,
    ol.discount_amount,
    ol.net_line_amount,
    ol.is_quantity_outlier
FROM order_lines AS ol
LEFT JOIN {{ ref('dim_date') }} AS dt
    ON DATE(ol.order_datetime) = dt.full_date
-- Pick the customer version that was valid when the order was placed
LEFT JOIN {{ ref('dim_customer') }} AS cst
    ON  ol.customer_id = cst.customer_id
    AND DATE(ol.order_datetime) >= cst.effective_date
    AND DATE(ol.order_datetime) <  cst.expiration_date
LEFT JOIN {{ ref('dim_restaurant') }} AS rst
    ON ol.restaurant_id = rst.restaurant_id
LEFT JOIN {{ ref('dim_driver') }} AS drv
    ON ol.driver_id = drv.driver_id
LEFT JOIN {{ ref('dim_menu_item') }} AS itm
    ON ol.item_id = itm.item_id
