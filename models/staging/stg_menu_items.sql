-- stg_menu_items: one row per menu item.

WITH source AS (
    SELECT *
    FROM {{ source('final_project', 'fp_menu_items') }}
)

SELECT
    CAST(item_id AS INT64)                  AS item_id,
    CAST(restaurant_id AS INT64)            AS restaurant_id,
    TRIM(item_name)                         AS item_name,
    -- 'DRINK', 'drink', 'Drink' -> 'Drink' (same rule as Milestone 2)
    INITCAP(LOWER(TRIM(item_category)))     AS item_category,
    CAST(ROUND(base_price, 2) AS NUMERIC)   AS base_price
FROM source
