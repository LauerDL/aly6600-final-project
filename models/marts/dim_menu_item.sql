-- dim_menu_item: one row per menu item (214). Type 1.
-- Restaurant name and cuisine are flattened in, so item analyses need no extra join.

WITH items AS (
    SELECT *
    FROM {{ ref('stg_menu_items') }}
),

restaurants AS (
    SELECT
        restaurant_id,
        restaurant_name,
        cuisine
    FROM {{ ref('stg_restaurants') }}
)

SELECT
    FARM_FINGERPRINT(CAST(itm.item_id AS STRING))   AS item_key,
    itm.item_id,
    itm.item_name,
    itm.item_category,
    itm.base_price,
    rst.restaurant_name,
    rst.cuisine
FROM items AS itm
LEFT JOIN restaurants AS rst
    ON itm.restaurant_id = rst.restaurant_id
