# Migration to Snowflake — Guide & Plan

PrintTimeUSA Data Warehouse | **Experimental branch `experiment/snowflake` — never merged.**

This runs the *existing* PrintTimeUSA warehouse on **Snowflake + dbt**, reusing every
asset already in this repo. It parallels the Databricks migration
(`MIGRATION_TO_DATABRICKS_GUIDE.md`) but targets Snowflake and adds Snowflake-native
ingestion (stages, `COPY`, Snowpipe, External Access + Tasks).

> Status: **Step 0 — structure created.** Everything below is the step-by-step plan;
> we fill it in one step at a time. Nothing here is built or validated yet.

## Goal

Demonstrate the same medallion warehouse — bronze → silver → gold, SCD2, data quality,
semantic layer — on Snowflake, with Snowflake-native EL. Keep the architecture, docs,
ADRs, and dbt logic; change only the engine and the load path.

## Layer naming — medallion ↔ dbt STG / INT / MART

Same architecture, two vocabularies. A Snowflake/dbt audience (e.g. the UC Merced
"STG / INT / MART" wording) maps 1:1 to this project's medallion layers:

| dbt term | This project | What happens there |
|---|---|---|
| **STG** (staging) | bronze → silver clean step | clean, recast, standardize — one model per source, no business logic |
| **INT** (intermediate) | silver (joins/logic) | joins + business logic (SCD2 prep, derived flags) — not exposed to BI |
| **MART** | gold | Kimball `dim_*` / `fact_*` + the semantic layer, business-facing |

RAW = bronze (the landing layer). The folders keep the medallion names; this table is the
translation for anyone who speaks STG/INT/MART.

## What is REUSED as-is (not re-created)

| Asset | Where | Reused how |
|---|---|---|
| Architecture & decisions | `docs/adr/` (15 ADRs) | Unchanged; one **new** ADR records the Snowflake target |
| Data dictionaries, mappings, validation set | `docs/data_dictionary/`, `docs/source_to_dw_mapping/`, `docs/silver_validation_and_transformation_set.md` | Unchanged — the spec still governs |
| DDL spec | `sql/bronze|silver|gold|audit/` | Reference for the Snowflake DDL (dialect-adapted) |
| dbt models | `dbt/printtime_dw/models/` (silver + gold + semantic) | Reused; only **dialect-specific spots** change |
| Python extractors | `ingestion/extract/` | Unchanged — they read the OLTP source the same way |
| Source database | the OLTP (invoices, payments, customers, products…) | Same source; loaded into Snowflake instead of Postgres/Databricks |

## What this branch ADDS (new, Snowflake-specific)

| New | Path | Purpose |
|---|---|---|
| Platform setup | `snowflake/01_setup_rbac_masking.sql` | Warehouse, DB, schemas, RBAC roles, PII masking |
| File ingestion | `snowflake/02_stages_formats_raw_snowpipe.sql` | Stages, file formats (CSV/Parquet/JSON→VARIANT), `COPY`, Snowpipe |
| Native API extract | `snowflake/03_api_external_access_task.sql` | External Access + Python stored proc + Task graph |
| Snowflake load path | `ingestion/load/snowflake_loader.py` | Parallels `bronze_loader.py`; lands RAW via `write_pandas` |
| dbt target | `dbt/printtime_dw/profiles.yml` | Add a `snowflake` output (alongside dev/prod/databricks) |
| Decision record | `docs/adr/022-snowflake-target.md` | Why Snowflake, what changed, dialect notes |

## Step-by-step plan

- [x] **Step 0 — Structure.** Branch + folders + this plan. *(done)*
- [ ] **Step 1 — Platform.** Fill `snowflake/01` (warehouse, DB, schemas bronze/silver/gold/audit, RBAC, masking).
- [ ] **Step 2 — RAW + ingestion.** Snowflake RAW DDL from `sql/bronze/`; add `snowflake_loader.py`; file-stage + `COPY` + Snowpipe (`snowflake/02`).
- [ ] **Step 3 — API source (optional).** External Access + stored proc + Task (`snowflake/03`).
- [ ] **Step 4 — dbt target.** Add the `snowflake` output to `profiles.yml`.
- [ ] **Step 5 — Dialect pass.** Port the dbt models' Snowflake-sensitive spots (e.g. `make_date` → `DATE_FROM_PARTS`, identifier casing, `VARIANT` flattening).
- [ ] **Step 6 — Validate.** `dbt parse` → `dbt build` against the Snowflake target; fix what it flags.
- [ ] **Step 7 — ADR.** Write `docs/adr/022-snowflake-target.md`; log issues in `ERROR_AND_FIX_LOG.md`.

## Guardrails

- **Never merge this branch.** It's an experiment; `main` stays on the current stack.
- **Spec-first still applies** (`dw-spec-first`): the ADRs, DDL, and mappings remain the source of truth; Snowflake is a new engine for the same spec.
