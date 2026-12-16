# Module 5 — Data Quality Framework & Advanced Analytics SQL

## Responsibility and workflow

The project has a single owner for each stage. The existing Python scripts remain responsible for extraction and transformation. Module 5 does not clean raw data again and does not rebuild or overwrite the team's curated tables.

1. `src/market_pipeline/extract.py` downloads daily market data and appends it to `raw.prices`; company metadata is upserted into `raw.companies`.
2. `src/market_pipeline/load_to_postgres.py` reads `raw`, cleans and deduplicates records, calculates the agreed technical indicators, and upserts `analytics.dim_companies` and `analytics.fact_daily_prices`.
3. dbt reads only `analytics.dim_companies` and `analytics.fact_daily_prices`. It runs data-quality tests and creates two Module 5 outputs in the existing `analytics` schema: `advanced_stock_analytics` (view) and `data_quality_report` (table).
4. Airflow runs these stages in that order.

**Important:** dbt does not create, replace, or alter `analytics.dim_companies` or `analytics.fact_daily_prices`. The custom schema macro was removed; dbt's two output names are new objects in the existing `analytics` schema.

## Module 5 deliverables

### Data Quality Rules

The report checks null/blank/corrupted company symbols, blank company names, duplicate company symbols, null/blank price business keys, duplicate `(symbol, trade_date)` keys, invalid ticker format, null/non-positive OHLC and adjusted-close values, `high < low`, negative volume, orphan fact rows, and empty core tables. `total_records_checked` is the number of records in the relevant table; duplicate checks count offending duplicate key groups.

`status = PASS` means zero failed rows. `status = FAIL` means the rule found invalid records. The final dbt test fails the build if any report row is not PASS.

### Advanced Analytics SQL

`models/analytics/advanced_stock_analytics.sql` uses a CTE and window functions: `LAG()` for the previous adjusted close, `AVG() OVER()` for a 20-row moving average and average volume, and `ROW_NUMBER()` to identify the latest record per symbol. It derives daily return from adjusted close.

## Run locally

Set `DB_HOST`, `PGPORT`, `PGDATABASE`, `PGUSER`, and `PGPASSWORD` for the PostgreSQL database. Then from the project root run:

```bash
python src/market_pipeline/extract.py
python src/market_pipeline/load_to_postgres.py
cd dbt
dbt debug --profiles-dir .
dbt build --profiles-dir .
```

Review the report:

```sql
SELECT check_name, table_name, total_records_checked, failed_rows, status, checked_at
FROM analytics.data_quality_report
ORDER BY status DESC, table_name, check_name;
```

Review advanced SQL output:

```sql
SELECT * FROM analytics.advanced_stock_analytics
WHERE latest_rank = 1
ORDER BY symbol;
```

## Validation status

The ZIP supplied for review contains prior dbt logs showing an earlier build with 36 PASS, 2 WARN, 0 ERROR. Those warnings came from duplicate raw overlap rows and a report accepted-values mismatch in the old design. That old build did not validate the final agreed workflow because it read `raw` and built duplicate marts in `analytics_dbt`. The revised files must be run against the actual PostgreSQL database to confirm the current data-quality outcome.
