-- dim_date: one row per day from the first to the last order date.

WITH bounds AS (
    SELECT
        MIN(DATE(order_datetime)) AS start_date,
        MAX(DATE(order_datetime)) AS end_date
    FROM {{ ref('stg_orders') }}
)

SELECT
    CAST(FORMAT_DATE('%Y%m%d', full_date) AS INT64)     AS date_key,
    full_date,
    EXTRACT(YEAR FROM full_date)                        AS year,
    EXTRACT(QUARTER FROM full_date)                     AS quarter,
    EXTRACT(MONTH FROM full_date)                       AS month_number,
    FORMAT_DATE('%B', full_date)                        AS month_name,
    FORMAT_DATE('%A', full_date)                        AS day_name,
    EXTRACT(DAYOFWEEK FROM full_date) IN (1, 7)         AS is_weekend
FROM bounds,
    UNNEST(GENERATE_DATE_ARRAY(bounds.start_date, bounds.end_date)) AS full_date
