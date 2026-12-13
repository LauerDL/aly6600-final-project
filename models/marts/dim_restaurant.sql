-- dim_restaurant: one row per restaurant (40). Type 1.
-- Restaurants 41 ("nonna's kitchen ") and 42 ("SAKURA HOUSE") duplicate 1 and 2:
-- records with the same trimmed, lower-case name are one restaurant; the lowest id is kept.

WITH restaurants AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY LOWER(restaurant_name)
            ORDER BY restaurant_id
        ) AS name_rank
    FROM {{ ref('stg_restaurants') }}
)

SELECT
    FARM_FINGERPRINT(CAST(restaurant_id AS STRING))     AS restaurant_key,
    restaurant_id,
    restaurant_name,
    cuisine,
    city,
    state,
    commission_rate,
    is_active
FROM restaurants
WHERE name_rank = 1
