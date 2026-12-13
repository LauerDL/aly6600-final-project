-- stg_orders: one row per source order line. Cleans and type-casts fp_orders.

WITH source AS (
    SELECT *
    FROM {{ source('final_project', 'fp_orders') }}
)

SELECT
    CAST(order_id AS INT64)                 AS order_id,
    CAST(item_id AS INT64)                  AS item_id,
    CAST(customer_id AS INT64)              AS customer_id,
    CAST(restaurant_id AS INT64)            AS restaurant_id,
    CAST(driver_id AS INT64)                AS driver_id,
    CAST(order_datetime AS DATETIME)        AS order_datetime,
    CAST(quantity AS INT64)                 AS quantity,
    -- Money from FLOAT64 to NUMERIC so sums are exact
    CAST(ROUND(unit_price, 2) AS NUMERIC)   AS unit_price,
    CAST(ROUND(line_total, 2) AS NUMERIC)   AS line_total,
    -- 782 discounts are NULL: kept as NULL (unknown), not 0
    CAST(ROUND(discount, 2) AS NUMERIC)     AS discount,
    -- Tip is an order-level value repeated on every line; fct_orders takes it once per order
    CAST(ROUND(tip, 2) AS NUMERIC)          AS tip,
    -- 'PayPal' / 'paypal', 'Card' / 'card' -> one spelling each
    LOWER(TRIM(payment_method))             AS payment_method,
    -- delivered / Delivered / DELIVERED / cancelled / Cancelled -> 'delivered' or 'cancelled'
    LOWER(TRIM(order_status))               AS order_status
FROM source
