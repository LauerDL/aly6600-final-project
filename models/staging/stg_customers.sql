-- stg_customers: one row per customer. Cleaned before the snapshot so a casing
-- difference ('austin' vs 'Austin') is not recorded as a Type 2 change.

WITH source AS (
    SELECT *
    FROM {{ source('final_project', 'fp_customers') }}
)

SELECT
    CAST(customer_id AS INT64)      AS customer_id,
    TRIM(first_name)                AS first_name,
    TRIM(last_name)                 AS last_name,
    LOWER(TRIM(email))              AS email,
    TRIM(phone)                     AS phone,
    TRIM(zip)                       AS zip,
    INITCAP(TRIM(city))             AS city,
    UPPER(TRIM(state))              AS state,
    INITCAP(TRIM(loyalty_tier))     AS loyalty_tier,
    signup_date
FROM source
