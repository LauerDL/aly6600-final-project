-- dim_customer: one row per customer version. Type 2 on city, state, zip, loyalty_tier
-- (from snap_customers); names and email are Type 1 (current values from staging).

WITH versions AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY dbt_valid_from
        ) AS version_number
    FROM {{ ref('snap_customers') }}
),

customers AS (
    SELECT
        customer_id,
        first_name,
        last_name,
        email
    FROM {{ ref('stg_customers') }}
)

SELECT
    FARM_FINGERPRINT(ver.dbt_scd_id)                        AS customer_key,
    ver.customer_id,
    cst.first_name,
    cst.last_name,
    cst.email,
    ver.city,
    ver.state,
    ver.zip,
    ver.loyalty_tier,
    -- The snapshot only starts recording now, so the first version is back-dated;
    -- otherwise every past order would fall before it and find no customer row.
    IF(ver.version_number = 1, DATE '1900-01-01', DATE(ver.dbt_valid_from)) AS effective_date,
    COALESCE(DATE(ver.dbt_valid_to), DATE '9999-12-31')     AS expiration_date,
    IF(ver.dbt_valid_to IS NULL, 'Y', 'N')                  AS is_current
FROM versions AS ver
LEFT JOIN customers AS cst
    ON ver.customer_id = cst.customer_id
