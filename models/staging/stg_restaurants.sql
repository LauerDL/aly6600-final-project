-- stg_restaurants: one row per restaurant record (duplicates are removed in dim_restaurant).

WITH source AS (
    SELECT *
    FROM {{ source('final_project', 'fp_restaurants') }}
)

SELECT
    CAST(restaurant_id AS INT64)                AS restaurant_id,
    TRIM(restaurant_name)                       AS restaurant_name,
    INITCAP(TRIM(cuisine))                      AS cuisine,
    TRIM(zip)                                   AS zip,
    INITCAP(TRIM(city))                         AS city,
    UPPER(TRIM(state))                          AS state,
    CAST(ROUND(commission_rate, 4) AS NUMERIC)  AS commission_rate,
    -- Source stores 1 / 0 as INTEGER
    (is_active = 1)                             AS is_active
FROM source
