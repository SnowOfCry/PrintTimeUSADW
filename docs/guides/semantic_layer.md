# Semantic Layer (dbt / MetricFlow) — guide

PrintTimeUSA Data Warehouse | Governed metrics over the gold star (ADR-021).

## What it is

A **tool-agnostic** layer of governed metrics defined once and consumed identically
by the dbt Semantic Layer, the `mf` CLI, and (over time) Power BI / Tableau. It is
**separate from** the `gold/bi/` serving layer (ADR-017): `bi_` views are the
Power-BI-specific physical model; the semantic layer is the system of record for
*metric definitions*.

Files:

| File | Contents |
|---|---|
| `dbt/printtime_dw/models/gold/semantic/_semantic_models.yml` | Entities, dimensions, measures over the 3 facts + conformed dimensions |
| `dbt/printtime_dw/models/gold/semantic/_metrics.yml` | The business metrics |

## Install

The semantic layer is parsed and **validated by dbt-core itself** — `dbt parse` builds the
semantic manifest and checks the models and metrics, so nothing extra is needed to validate it
(this is what CI runs). To *query* the layer with the MetricFlow CLI, install `dbt-metricflow`
separately, matching the dbt-core 1.8 line (keep it in its own venv so it never has to
co-resolve with — and break — the pinned dbt stack):

```bash
pip install "dbt-metricflow==0.7.1"   # 0.7.x targets dbt-core 1.8 (0.6.x is 1.7, 0.8.x is 1.9)
```

## Validate

```bash
cd dbt/printtime_dw
dbt parse                 # builds the semantic manifest (target/semantic_manifest.json)
mf validate-configs       # checks entities join, measures resolve, metrics are well-formed
mf list metrics           # the governed metric catalogue
mf list dimensions --metrics total_revenue
```

> `make_date(date_key)` is the one dialect-sensitive expression. It is written for
> both the Postgres `dev` target and the Databricks `databricks` target; validate on
> whichever you run (`dbt parse --target databricks`).

## Query

```bash
# Revenue and margin by month
mf query --metrics total_revenue,gross_margin_pct --group-by metric_time__month

# Revenue by store region, this year
mf query --metrics total_revenue --group-by store__store_region \
         --where "{{ TimeDimension('metric_time','year') }} = '2026-01-01'"

# Gross vs refunds (split on is_refund, never on sign)
mf query --metrics gross_payments,refund_amount,net_payments --group-by metric_time__month

# Top categories by gross profit
mf query --metrics gross_profit,gross_margin_pct --group-by product__category_description \
         --order -gross_profit --limit 10

# Customer base (semi-additive snapshot → latest in window)
mf query --metrics customers_count,active_customers,average_lifetime_value
```

## The metric catalogue

**Sales** — `total_revenue`, `total_sales_cost`, `gross_profit`, `gross_margin`,
`gross_margin_pct`, `units_sold`, `order_count`, `average_order_value`.

**Payments** — `net_payments` (refunds netted), `gross_payments`, `refund_amount`
(negative by convention), `tax_collected`, `total_fees`.

**Customer (snapshot, semi-additive)** — `customers_count`, `active_customers`,
`total_lifetime_sales`, `total_open_ar`, `average_lifetime_value`.

## Rules baked in (do not re-derive in a BI tool)

- **Revenue** = `SUM(sales_amount)`.
- **Gross margin %** = `gross_profit / total_revenue × 100` — a ratio on aggregates,
  never a row-level average.
- **Refunds** are stored negative with a `parent_payment_key`; `net_payments` nets
  them; `gross_payments` / `refund_amount` split on `is_refund`, never on the sign
  (backlog #5).

## Known limitations

- **Role-playing dates:** only the primary date role per fact is wired (order date,
  payment date, snapshot date). `first_order_date` / `last_order_date` need a separate
  dimension alias and are deferred (ADR-021, Consequences).
- `make_date(date_key)` must be re-checked if a third SQL dialect is added.
