# Food Delivery Star Schema (ALY6600 Final Project)

## 1. Project Overview

This project turns a food delivery dataset into a star schema that answers business questions about orders, revenue, tips and customers. The raw data is one flat order table plus four reference tables in BigQuery. I profiled the data (Milestone 1), normalized it and wrote analytical SQL (Milestone 2), designed a Kimball star schema and built it with dbt (Milestone 3), and built a Power BI dashboard on top of the star schema (Milestone 4).

The business process is customer order fulfilment: a customer orders items from one restaurant, pays, and a driver delivers the order, or the order is cancelled.

## 2. Data Sources

All five source tables are in the BigQuery dataset `final_project`.

| Table | Rows | Description |
| --- | --- | --- |
| fp_orders | 5,011 | One row per item on an order (2,600 orders). Order, customer, restaurant and item details are repeated on every line. |
| fp_customers | 200 | One row per customer, with city, state, zip and loyalty tier. |
| fp_drivers | 30 | One row per driver, with vehicle type, region and status. |
| fp_menu_items | 214 | One row per menu item, with category and base price. |
| fp_restaurants | 42 | One row per restaurant record, with cuisine, commission rate and active status. |

Data quality issues found during profiling and how they are handled:

- order_status, payment_method and item_category had several spellings (for example delivered, Delivered, DELIVERED). They are cleaned once in the staging models.
- (order_id, item_id) is not unique: 23 pairs appear twice. Each line gets its own key in int_order_lines.
- Tip is an order-level value repeated on every line. Summing it per line gives 11,233.0 instead of the correct 5,831.5, so tip is stored once per order in fct_orders.
- Some lines have quantity = 99, which pushes line_total up to 2,328.48 and makes up almost half of all revenue. These lines are kept but flagged with is_quantity_outlier, and the analysis excludes them.
- 782 lines have no discount and 898 lines have no tip. These are kept as NULL (unknown) instead of 0.
- Restaurants 41 and 42 are duplicates of restaurants 1 and 2 ("nonna's kitchen " with a trailing space and "SAKURA HOUSE"). They are removed in dim_restaurant.

## 3. Dimensional Model

![ERD](docs/erd.png)

The main fact table is fct_order_lines, with a grain of one row per item line on a customer order. I chose the line grain because item, item category and quantity only exist at the line level. At the order grain, questions like revenue by item category could not be answered.

Tip belongs to the whole order, so it is stored in a second fact table, fct_orders, at one row per order. Both fact tables share the same dimensions.

| Table | Type | Grain / content |
| --- | --- | --- |
| fct_order_lines | Fact | One row per order line. Measures: quantity, unit_price, line_total, discount_amount, net_line_amount. |
| fct_orders | Fact | One row per order. Measures: line_count, item_quantity, net_item_amount, tip_amount. |
| dim_customer | Dimension (SCD Type 2) | One row per customer version. |
| dim_restaurant | Dimension | One row per restaurant (40 after removing duplicates). |
| dim_driver | Dimension | One row per driver. |
| dim_menu_item | Dimension | One row per menu item. Restaurant name and cuisine are flattened in. |
| dim_date | Dimension | One row per day from the first to the last order date. |

order_id, payment_method and order_status are kept in the fact tables as degenerate dimensions, because they have no other attributes.

Measures: quantity, line_total, discount_amount and net_line_amount are fully additive. unit_price is non-additive because it is a price. tip_amount is additive at the order grain only; at the line grain it would be counted once per line.

## 4. SCD Decisions

dim_customer is the only Type 2 dimension. city, state, zip and loyalty_tier are tracked as Type 2, because revenue by city and by loyalty tier should use the values the customer had when they ordered. For example, if customer 5 moves from Austin to Round Rock, Austin should keep the revenue from orders placed before the move. first_name, last_name and email are Type 1, because changes to them are corrections.

The other dimensions are Type 1. The source only holds current values for restaurants and drivers, and none of my analysis needs their history. hire_date and the calendar values in dim_date are Type 0.

Type 2 is implemented with the dbt snapshot snap_customers (check strategy, unique key customer_id, check columns city, state, zip and loyalty_tier). dim_customer turns the snapshot into effective_date, expiration_date and is_current. The current version has expiration_date 9999-12-31 and is_current = 'Y'. The first version of each customer starts at 1900-01-01, because the snapshot only started recording in 2026 and every past order needs a matching customer version.

I tested this by changing customer 5's city from Austin to Round Rock and running dbt snapshot again. The Austin row was closed and a Round Rock row was opened:

![Snapshot after change](docs/snapshot_after.png)

## 5. dbt Pipeline and DAG

![DAG](docs/dag.png)

The project has four layers:

- Staging (views): stg_orders, stg_customers, stg_drivers, stg_menu_items, stg_restaurants. One model per source table, read with source(). They only clean and cast: money to NUMERIC, text values lower-cased or capitalized, category casing fixed.
- Snapshot: snap_customers, built from stg_customers so that a casing difference is not recorded as a real change.
- Intermediate (view): int_order_lines. Adds a stable line key (a hash of each line's values), net_line_amount (line_total minus discount, with unknown discount treated as 0) and the is_quantity_outlier flag.
- Marts (tables): fct_order_lines, fct_orders and the five dimensions, all built with ref(). fct_order_lines looks up the customer version that was valid on the order date.

Folder structure:

```
models/
  staging/        _sources.yml, staging.yml, stg_*.sql
  intermediate/   int_order_lines.sql
  marts/          fct_*.sql, dim_*.sql, marts.yml
snapshots/        snap_customers.sql
tests/            assert_order_tips_counted_once.sql
dbt_project.yml
```

## 6. Testing Strategy

There are eight tests. I put them where the pipeline is most likely to give wrong numbers without any error. Each test is annotated in marts.yml (the custom test in its SQL file).

| Test | Column | What it protects |
| --- | --- | --- |
| unique | fct_order_lines.order_line_key | (order_id, item_id) repeats 23 times; a colliding key would double those lines' revenue in a join. |
| unique | fct_orders.order_id | Each tip must be stored once; a duplicate order would count its tip twice. |
| unique | dim_customer.customer_key | Duplicate keys would cause fan-out when facts join to customers. |
| not_null | fct_order_lines.order_line_key | Every line must have a key to be counted correctly. |
| not_null | fct_order_lines.customer_key | NULL means an order date matched no customer version, and the line would drop out of customer reports. |
| accepted_values | fct_order_lines.order_status | Only delivered and cancelled; a new spelling would silently remove revenue from delivered-only queries. |
| relationships | fct_order_lines.customer_key to dim_customer | Every line must point to an existing customer version. |
| custom SQL | assert_order_tips_counted_once | Total tip in fct_orders must be 5,831.5, not the 11,233.0 from summing lines. |

All eight tests pass:

![dbt test](docs/dbt_test.png)

## 7. Dashboard

The dashboard was built in Power BI Desktop, connected to the star schema in the BigQuery dataset `dbt_mp2` (not the raw tables). It answers one question: where does delivered revenue come from, and is the loyalty program making customers order more?

- KPI cards: delivered net revenue, delivered orders, average order value and cancellation rate.
- View 1, monthly net revenue trend: is the business growing month to month?
- View 2, net revenue by cuisine: which cuisines bring in the most revenue?
- View 3, orders per customer and average order value by loyalty tier: do higher tiers order more often or spend more?
- Slicers: customer city and loyalty tier (both from dim_customer).

The tier comparison uses the loyalty tier from the customer version that was valid when each order was placed. The whole page covers the 13 full months from January 2024 to January 2025; February 2025 is filtered out because the data stops early that month. The highlighted finding is that higher tiers do not order more: Bronze and Silver customers average about 11.6 delivered orders each and Gold about 11.1, Gold has the highest cancellation rate (12.3% against 10.7% for Bronze), and average order value stays between 35.11 and 37.17 dollars for all three tiers.

![Dashboard](docs/dashboard.png)

## 8. Assumptions and Limitations

- The quantity = 99 lines are treated as data errors and excluded from analysis. I did not confirm this with the business. If they are real bulk orders, revenue in the dashboard is understated by almost half.
- An unknown discount is treated as no discount when calculating net revenue. If those 782 lines actually had discounts, net revenue is slightly overstated.
- Lines that are identical in every column are kept. If they are double loads, revenue for those orders is overstated.
- The snapshot records when the warehouse noticed a change, not when it actually happened. Customer 5 probably moved before 2026, but all of their past orders still point to the Austin version.
- Restaurant and driver attributes are Type 1. Driver 4 is Inactive now but made 110 deliveries, and 11 inactive restaurants still have orders, so reports by current status do not show what was true at the time of each order.
- Duplicate restaurants are matched on trimmed, lower-cased names. A duplicate with a different spelling would not be caught.
- dim_date only covers the dates between the first and last order. New orders outside that range need a dbt run to extend it.

## 9. Setup Instructions

Requirements: a Google Cloud project with BigQuery, and dbt (dbt Cloud, or dbt Core with the dbt-bigquery adapter).

1. Load the five source tables into a BigQuery dataset named `final_project`. If you use a different name, change `schema:` in `models/staging/_sources.yml`.
2. Clone this repository.
   ```
   git clone https://github.com/LauerDL/aly6600-final-project.git
   ```
3. Connect dbt to BigQuery.
   - dbt Cloud: create a project, connect it to BigQuery and to this repository, and set your development dataset (for example `dbt_mp2`) in your credentials.
   - dbt Core: run `pip install dbt-bigquery`, then add a profile to `~/.dbt/profiles.yml` with the same name as `profile:` in `dbt_project.yml`, using your GCP project id and a target dataset such as `dbt_mp2`. Check it with `dbt debug`.
4. Build everything (staging, snapshot, intermediate, marts and tests) in dependency order:
   ```
   dbt build
   ```
5. Check the results. dbt test should show 8 passing tests, and the target dataset should contain fct_order_lines (5,011 rows), fct_orders (2,600 rows), dim_customer, dim_restaurant (40 rows), dim_driver, dim_menu_item and dim_date. The snapshot is written to `<target dataset>_snapshots.snap_customers`.
6. Dashboard: open Power BI Desktop, choose Get Data, then Google BigQuery, sign in, and load the seven fct_ and dim_ tables from the target dataset. Power BI links them on the matching _key columns.

To see the Type 2 behaviour, change a tracked column in `final_project.fp_customers` (for example a customer's city) and run `dbt snapshot` and then `dbt run` again.
