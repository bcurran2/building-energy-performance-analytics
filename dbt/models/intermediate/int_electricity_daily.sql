select
    building_id,
    site_id,
    date(observed_at) as obs_date,
    count(*) as hours_observed,
    sum(kwh) as kwh,
    avg(kwh) as avg_kw,
    max(kwh) as peak_kw
from {{ ref('stg_bdg2__electricity') }}
group by 1, 2, 3