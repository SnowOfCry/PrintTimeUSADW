# `snowflake/` — Snowflake platform setup

Snowflake-native setup for the `experiment/snowflake` branch (never merged). Parallels
`docker/postgres/` and the Databricks asset bundle, but for Snowflake. See the plan in
[`docs/migration/MIGRATION_TO_SNOWFLAKE_GUIDE.md`](../docs/migration/MIGRATION_TO_SNOWFLAKE_GUIDE.md).

Run order (in a Snowflake worksheet, once the account exists):

| File | What it sets up | Status |
|---|---|---|
| `01_setup_rbac_masking.sql` | Warehouse, database, bronze/silver/gold/audit schemas, RBAC roles, PII masking | stub |
| `02_stages_formats_raw_snowpipe.sql` | File formats (CSV/Parquet/JSON), stage, RAW tables (incl. VARIANT), `COPY`, Snowpipe | stub |
| `03_api_external_access_task.sql` | External Access integration + Python stored proc + Task graph (native API extract) | stub |

All three are **stubs** right now — filled in step by step per the migration plan.
