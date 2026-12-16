select symbol, trade_date from {{ source('analytics_core','fact_daily_prices') }} 
where open is null or high is null or low is null or close is null or adj_close is null or open <= 0 or high <= 0 or low <= 0 
or close <= 0 or adj_close <= 0 or high < low or volume < 0
