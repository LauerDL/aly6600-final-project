-- fct_orders
-- Grain: one row per customer order (2,600 rows).
-- Holds tip, which belongs to the whole order: summing it on fct_order_lines would count
-- it once per line (11,233.0 instead of 5,831.5).

WITH order_lines AS (
    SELECT *
    FROM {{ ref('int_order_lines') }}
),

order_totals AS (
    SELECT
        order_id,
        COUNT(*)                    AS line_count,
        SUM(quantity)               AS item_quantity,
        SUM(net_line_amount)        AS net_item_amount,
        -- tip is the same on every line of an order (Milestone 2 check), so MAX takes
        -- it once; NULL only when no line has a tip recorded
        MAX(tip)                    AS tip_amount
    FROM order_lines
    GROUP BY order_id
),

order_keys AS (
    -- Every line of an order has the same keys; reuse them so both facts match
    SELECT
        order_id,
        ANY_VALUE(payment_method)   AS payment_method,
        ANY_VALUE(order_status)     AS order_status,
        ANY_VALUE(date_key)         AS date_key,
        ANY_VALUE(customer_key)     AS customer_key,
        ANY_VALUE(restaurant_key)   AS restaurant_key,
        ANY_VALUE(driver_key)       AS driver_key,
        ANY_VALUE(order_datetime)   AS order_datetime
    FROM {{ ref('fct_order_lines') }}
    GROUP BY order_id
)

SELECT
    ok.order_id,                -- DD
    ok.payment_method,          -- DD
    ok.order_status,            -- DD
    ok.date_key,
    ok.customer_key,
    ok.restaurant_key,
    ok.driver_key,
    ok.order_datetime,
    ot.line_count,
    ot.item_quantity,
    ot.net_item_amount,
    ot.tip_amount
FROM order_keys AS ok
JOIN order_totals AS ot
    ON ok.order_id = ot.order_id
