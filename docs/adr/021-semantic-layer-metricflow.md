# ADR-021: Governed metrics in the dbt Semantic Layer (MetricFlow), separate from the BI serving layer

- **Status:** Accepted
- **Date:** 2026-11-24
- **Decision-makers:** Erick Palma (Data Engineer)
- **Consulted:** Freddy Vazquez (Manager)
- **Informed:** Jaime Chavez Jr (CEO)

## Context

The gold star schema answers "what happened," and the `gold/bi/` serving layer (ADR-017) shapes it for **Power BI** — physical views with the keys Power BI relates on and the expectation that ratios (gross margin %) are authored as DAX measures. That works inside Power BI, but it leaves the **metric definitions** living in the BI tool. The moment a second consumer appears — Tableau (planned in ADR-017), a notebook, `mf query`, an API — each re-implements "revenue," "gross margin," and the refund split in its own dialect, and the definitions drift. The project has already paid down this risk once by **encoding** the rules in SQL and comments:

- Revenue = `SUM(sales_amount)` (`bi_revenue_real`, `bi_margin_vs_paper_cost`).
- Gross margin % = `SUM(gross_profit) / SUM(sales_amount)` — a **ratio on aggregates, never a row-level average** (`bi_fact_sales` header).
- Refunds are stored **negative** with a `parent_payment_key`; `SUM(payment_amount)` nets them; gross-vs-refund is split on `is_refund`, **never on the sign** (`bi_fact_payments`, backlog #5).

What is missing is a single place those definitions live as **governed, queryable metrics** that every tool consumes identically.

## Decision

**Adopt the dbt Semantic Layer (MetricFlow) as the governed metric layer**, declared over the gold star in `models/gold/semantic/`:

- **`_semantic_models.yml`** — semantic models over the three facts (`fact_retail_sales`, `fact_payments`, `fact_customer_behavior_snapshot`) and the conformed dimensions. Each declares **entities** (the surrogate `*_key` join keys), **dimensions** (group-bys), and **measures** (aggregatable numbers bound to the gold DDL columns).
- **`_metrics.yml`** — business metrics that **reuse** the rules above, defined once: `total_revenue`, `gross_profit`, `gross_margin` / `gross_margin_pct`, `average_order_value`, `units_sold`, `order_count`; `net_payments`, `gross_payments`, `refund_amount`, `tax_collected`, `total_fees`; and the semi-additive snapshot metrics `customers_count`, `active_customers`, `total_lifetime_sales`, `total_open_ar`, `average_lifetime_value`.

Key modeling choices, all spec-driven:

- **Metrics ≠ serving layer.** The semantic layer is tool-agnostic definitions; `gold/bi/` stays the Power-BI-specific physical model. They are complementary, not duplicative — the BI layer can, over time, be pointed at these definitions instead of re-authoring them in DAX.
- **Joins on the version-specific surrogate key.** Facts carry the SCD2 version's `*_key`, so a fact→dimension join already yields the as-of version. The semantic layer therefore applies **no `is_current` filter** (that would corrupt historical correctness).
- **Time from the integer `date_key`.** Gold facts store the smart `date_key` (YYYYMMDD), not a `DATE`. Each fact derives its `agg_time_dimension` with `make_date(...)` (valid on both the Postgres `dev` and Databricks `databricks` targets), guarded by `date_key > 0` so the `-1` "Not Provided" member (ADR-011) maps to `NULL` rather than an illegal date.
- **Semi-additivity made explicit.** `fact_customer_behavior_snapshot` is a periodic snapshot: its measures use `non_additive_dimension` on the snapshot date (`window_choice: max`), so they sum across customers but read the **latest** snapshot in a window — never double-counting across snapshot dates.
- **Refund correctness carried through.** `is_refund` is a deterministic dimension (`parent_payment_key is not null`); `net_payments` nets refunds, `gross_payments`/`refund_amount` split on `is_refund`, matching backlog #5 exactly.

## Alternatives considered

1. **Keep metrics in the BI tool only (DAX in Power BI).** Rejected as the *sole* home: it ties every definition to Power BI and re-opens the drift the project already closed when a second consumer (Tableau, notebooks, API) appears. The BI layer remains, but it is no longer the system of record for *definitions*.
2. **A third-party semantic layer (Cube, LookML, AtScale).** Rejected: adds a separate service, language, and deployment outside the dbt project, duplicating lineage and governance the repo already has. MetricFlow lives in the same project, shares `ref()` lineage, and needs no extra runtime.
3. **Hand-rolled "one big wide mart" with metrics as columns.** Rejected: pre-computed metric columns can't express ratios, filtered cuts (gross vs refund), or semi-additive snapshots without fan-out, and bake grain choices in. MetricFlow composes these at query time from measures.
4. **Build the semantic models over `gold/bi/` instead of the gold star.** Rejected: the normalized star with conformed dimensions is MetricFlow's intended substrate (entities + joins); the `bi_` views are denormalized for Power BI. Binding to the star keeps one join graph and avoids coupling the governed layer to a tool-specific one.

## Consequences

**Positive**

- One definition per metric, consumed identically by the dbt Semantic Layer, `mf query`, and (in time) Power BI/Tableau — the drift risk is closed structurally, not by convention.
- Ratios, filtered metrics, and semi-additive snapshots are expressed correctly and centrally, with the refund and margin rules reused rather than re-derived.
- Shares the dbt project's lineage, tests, and CI; no new runtime to operate.

**Negative / accepted costs**

- No new hard dependency: dbt-core parses and validates the semantic layer via `dbt parse` (what CI runs). The MetricFlow CLI (`mf query`, `mf validate-configs`) is an **optional local install** pinned to the dbt-core 1.8 line (`dbt-metricflow==0.7.1`) — kept out of the core requirements because it must co-resolve with the pinned dbt-core, which is fragile (the 1.7-line `0.6.x` conflicts with `dbt-core==1.8.7`).
- The `make_date(date_key)` expression is the one dialect-sensitive spot; it is written to work on both current targets and guarded for the `-1` member, but a third adapter would need it re-checked.
- Role-playing dates are modeled for the **primary** role only (sales order date, payment date, snapshot date). Secondary roles (`first_order_date`, `last_order_date`) are left to a future enhancement, since MetricFlow needs a separate dimension alias per role.

## Related

- ADR-017 (BI serving layer — Power BI; this ADR is the tool-agnostic layer behind it) · ADR-001 (medallion — gold is the only source the semantic layer reads) · ADR-011 (`-1` Not Provided members) · ADR-015 (SCD2 keys the joins rely on)
- `sql/gold/002_create_gold_tables.sql` — the DDL the measures bind to
- `docs/guides/semantic_layer.md` — how to validate and query the layer
- backlog #5 — the refund sign convention reused here
