-- dim_driver: one row per driver (30). Type 1.

SELECT
    FARM_FINGERPRINT(CAST(driver_id AS STRING))     AS driver_key,
    driver_id,
    driver_name,
    vehicle_type,
    region,
    driver_status,
    hire_date
FROM {{ ref('stg_drivers') }}
