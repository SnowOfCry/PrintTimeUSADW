-- =============================================================================
-- metricflow_time_spine — required by the dbt Semantic Layer (ADR-021).
-- -----------------------------------------------------------------------------
-- MetricFlow needs a dense, day-grain date column (`date_day`) to anchor
-- metric_time, time-range filters and gap-filling. Rather than generate another
-- calendar, this reuses the conformed gold.dim_date (one row per day), excluding
-- the -1 "Not Provided" member (ADR-011). dbt 1.8 auto-detects a time spine by
-- the model name `metricflow_time_spine` exposing a `date_day` column.
-- Dialect-agnostic (no make_date): valid on the Postgres `dev` and Databricks
-- `databricks` targets alike.
-- =============================================================================
{{ config(materialized='view', tags=['gold', 'semantic']) }}

select
    date as date_day            -- DATE, day granularity
from {{ ref('dim_date') }}
where date_key > 0              -- exclude the -1 Not Provided member
