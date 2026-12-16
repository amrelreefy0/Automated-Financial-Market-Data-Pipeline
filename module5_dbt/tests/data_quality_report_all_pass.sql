select * from {{ ref('data_quality_report') }} where status <> 'PASS'
