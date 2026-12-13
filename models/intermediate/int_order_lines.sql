-- int_order_lines: one row per order line, with a stable line key and net amount.

WITH order_lines AS (
    SELECT *
    FROM {{ ref('stg_orders') }}
),

numbered AS (
    SELECT
        *,
        -- (order_id, item_id) repeats 23 times. Lines that still tie on all of these
        -- columns are identical rows, so numbering them 1 and 2 in any order is safe.
        ROW_NUMBER() OVER (
            PARTITION BY order_id, item_id, quantity, line_total, discount
            ORDER BY order_id
        ) AS line_occurrence
    FROM order_lines
)

SELECT
    -- Hash of the line's own values: the same line gets the same key on every reload,
    -- unlike the Milestone 2 ROW_NUMBER line_id, which could swap between tied lines.
    FARM_FINGERPRINT(
        FORMAT(
            '%d|%d|%d|%s|%s|%d',
            order_id,
            item_id,
            quantity,
            CAST(line_total AS STRING),
            IFNULL(CAST(discount AS STRING), 'null'),
            line_occurrence
        )
    )                                       AS order_line_key,
    order_id,
    item_id,
    customer_id,
    restaurant_id,
    driver_id,
    order_datetime,
    payment_method,
    order_status,
    quantity,
    unit_price,
    line_total,
    discount                                AS discount_amount,
    -- Net revenue rule from Milestone 2: unknown discount counts as no discount
    line_total - COALESCE(discount, 0)      AS net_line_amount,
    -- quantity = 99 pushes line_total up to 2,328.48 (almost half of all revenue).
    -- The lines are kept but flagged, and analyses exclude them.
    (quantity >= 99)                        AS is_quantity_outlier,
    tip
FROM numbered
