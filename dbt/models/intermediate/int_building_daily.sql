select
    e.building_id,
    e.site_id,
    e.obs_date,
    extract(year from e.obs_date) as obs_year,
    if(extract(year from e.obs_date) = 2016, 'baseline', 'comparison') as period,
    extract(dayofweek from e.obs_date) in (1, 7) as is_weekend,
    e.kwh,
    e.peak_kw,
    w.avg_temp_f,
    w.cdd,
    w.hdd,
    b.primary_space_use,
    b.floor_area_sqft
from {{ ref('int_electricity_daily') }} e
join {{ ref('int_building_quality') }} q
    on e.building_id = q.building_id
    and q.is_usable
join {{ ref('int_weather_daily') }} w
    on e.site_id = w.site_id
    and e.obs_date = w.obs_date
join {{ ref('stg_bdg2__buildings') }} b
    on e.building_id = b.building_id
where e.hours_observed = 24
    and w.hours_observed >= 20
    and e.kwh > 0