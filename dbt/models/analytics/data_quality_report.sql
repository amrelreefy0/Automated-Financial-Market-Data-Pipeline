{{ config(materialized='table') }}

-- One row per quality rule. All checks are performed against the final curated tables.
with companies as (
    select * from {{ source('analytics_core', 'dim_companies') }}
),
prices as (
    select * from {{ source('analytics_core', 'fact_daily_prices') }}
),
checks as (
    select 'company_symbol_null_or_blank' as check_name, 'analytics.dim_companies' as table_name,
           (select count(*) from companies) as total_records_checked,
           (select count(*) from companies where symbol is null or trim(symbol) = '') as failed_rows
    union all
    select 'company_symbol_corrupted', 'analytics.dim_companies',
           (select count(*) from companies),
           (select count(*) from companies where symbol is not null and trim(symbol) <> ''
             and (upper(trim(symbol)) !~ '^[A-Z0-9][A-Z0-9.^=-]{0,14}$'
                  or lower(trim(symbol)) in ('nan','null','none','n/a','na','undefined')))
    union all
    select 'company_name_null_or_blank', 'analytics.dim_companies',
           (select count(*) from companies),
           (select count(*) from companies where company_name is null or trim(company_name) = '')
    union all
    select 'company_symbol_duplicate', 'analytics.dim_companies',
           (select count(*) from companies),
           (select count(*) from (select symbol from companies group by symbol having count(*) > 1) d)
    union all
    select 'price_business_key_null', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices where symbol is null or trim(symbol) = '' or trade_date is null)
    union all
    select 'price_business_key_duplicate', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from (select symbol, trade_date from prices group by symbol, trade_date having count(*) > 1) d)
    union all
    select 'price_symbol_corrupted', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices where symbol is not null and trim(symbol) <> ''
             and (upper(trim(symbol)) !~ '^[A-Z0-9][A-Z0-9.^=-]{0,14}$'
                  or lower(trim(symbol)) in ('nan','null','none','n/a','na','undefined')))
    union all
    select 'price_ohlc_null_or_nonpositive', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices where open is null or high is null or low is null
              or close is null or adj_close is null or open <= 0 or high <= 0
              or low <= 0 or close <= 0 or adj_close <= 0)
    union all
    select 'price_high_below_low', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices where high < low)
    union all
    select 'price_negative_volume', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices where volume < 0)
    union all
    select 'price_orphan_company', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           (select count(*) from prices p left join companies c on p.symbol = c.symbol where c.symbol is null)
    union all
    select 'empty_company_dimension', 'analytics.dim_companies',
           (select count(*) from companies),
           case when (select count(*) from companies) = 0 then 1 else 0 end
    union all
    select 'empty_daily_fact', 'analytics.fact_daily_prices',
           (select count(*) from prices),
           case when (select count(*) from prices) = 0 then 1 else 0 end
)
select
    check_name, table_name, total_records_checked, failed_rows,
    case when failed_rows = 0 then 'PASS' else 'FAIL' end as status,
    current_timestamp as checked_at
from checks
