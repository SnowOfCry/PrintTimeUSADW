"""
snowflake_loader.py  —  STUB (Step 2 of the Snowflake migration)

Snowflake load path for the RAW (bronze) layer. Parallels bronze_loader.py, but
lands into Snowflake instead of Postgres. Reuses the existing extractors in
ingestion/extract/ unchanged — only the destination changes.

TO FILL (Step 2):
    - get_snowflake_connection() from env vars (snowflake-connector-python)
    - load_dataframe_to_raw(df, target_table): standardize/stamp bronze metadata
      (as bronze_loader does) and append via write_pandas (stage + COPY under the hood)
    - VARIANT handling for the raw JSON payload column
See docs/migration/MIGRATION_TO_SNOWFLAKE_GUIDE.md.
"""
from __future__ import annotations

# TODO(Step 2): implement get_snowflake_connection() and load_dataframe_to_raw().
