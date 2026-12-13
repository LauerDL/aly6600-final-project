-- Custom test: each order's tip is counted once.
-- The flat table repeats tip on every line, so SUM(tip) there is 11,233.0 while the true
-- total is 5,831.5. fct_orders must match the one-tip-per-order total; the test returns a
-- row (and fails) if it does not.

WITH expected AS (
    SELECT SUM(order_tip) AS tip_total
    FROM (
        SELECT
            order_id,
            MAX(tip) AS order_tip
        FROM {{ source('final_project', 'fp_orders') }}
        GROUP BY order_id
    )
),

actual AS (
    SELECT CAST(SUM(tip_amount) AS FLOAT64) AS tip_total
    FROM {{ ref('fct_orders') }}
)

SELECT
    exp.tip_total AS expected_tip_total,
    act.tip_total AS fact_tip_total
FROM expected AS exp
CROSS JOIN actual AS act
WHERE ABS(exp.tip_total - act.tip_total) > 0.01
