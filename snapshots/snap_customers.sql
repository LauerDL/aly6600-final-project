{% snapshot snap_customers %}

{#-
    SCD Type 2 history for customer location and loyalty tier.
    check strategy: fp_customers has no updated_at column, so dbt compares these columns.
-#}

{{
    config(
        target_schema=target.schema ~ '_snapshots',
        unique_key='customer_id',
        strategy='check',
        check_cols=['city', 'state', 'zip', 'loyalty_tier']
    )
}}

SELECT
    customer_id,
    city,
    state,
    zip,
    loyalty_tier
FROM {{ ref('stg_customers') }}

{% endsnapshot %}
