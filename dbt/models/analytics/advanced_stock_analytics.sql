{{ config(materialized='view') }}

-- Module 5 analytical layer: reads only the curated analytics fact table.
with ordered_prices as (
    select
        symbol, trade_date, close, adj_close, volume,
        lag(adj_close) over (partition by symbol order by trade_date) as previous_adj_close,
        avg(close) over (
            partition by symbol order by trade_date
            rows between 19 preceding and current row
        ) as moving_average_20d,
        avg(volume::numeric) over (
            partition by symbol order by trade_date
            rows between 19 preceding and current row
        ) as average_volume_20d,
        row_number() over (partition by symbol order by trade_date desc) as latest_rank
    from {{ source('analytics_core', 'fact_daily_prices') }}
)
select
    symbol, trade_date, close, adj_close, volume, previous_adj_close,
    case when previous_adj_close > 0 then adj_close / previous_adj_close - 1 end as daily_return_sql,
    case when count(close) over (
        partition by symbol order by trade_date rows between 19 preceding and current row
    ) = 20 then moving_average_20d end as moving_average_20d,
    case when count(volume) over (
        partition by symbol order by trade_date rows between 19 preceding and current row
    ) = 20 then average_volume_20d end as average_volume_20d,
    latest_rank
from ordered_prices
