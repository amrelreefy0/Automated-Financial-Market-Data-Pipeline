select symbol, trade_date from {{ source('analytics_core','fact_daily_prices') }} group by symbol, trade_date having count(*) > 1
