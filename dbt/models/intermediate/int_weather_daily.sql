select
    site_id,
    date(observed_at) as obs_date,
    count(air_temp_f) as hours_observed,
    round(avg(air_temp_f), 2) as avg_temp_f,
    round(avg(greatest(air_temp_f - {{ var('cooling_base_f') }}, 0)), 3) as cdd,
    round(avg(greatest({{ var('heating_base_f') }} - air_temp_f, 0)), 3) as hdd
from {{ ref('stg_bdg2__weather') }}
where air_temp_f is not null
group by 1, 2