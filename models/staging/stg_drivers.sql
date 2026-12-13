-- stg_drivers: one row per driver. status is renamed so it is not confused with order_status.

WITH source AS (
    SELECT *
    FROM {{ source('final_project', 'fp_drivers') }}
)

SELECT
    CAST(driver_id AS INT64)        AS driver_id,
    TRIM(driver_name)               AS driver_name,
    INITCAP(TRIM(vehicle_type))     AS vehicle_type,
    INITCAP(TRIM(region))           AS region,
    hire_date,
    INITCAP(TRIM(status))           AS driver_status
FROM source
