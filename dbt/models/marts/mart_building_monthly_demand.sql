with monthly as (
    select
        building_id,
        site_id,
        date_trunc(obs_date, month) as month,
        count(*) as days_observed,
        sum(kwh) as kwh,
        max(peak_kw) as peak_kw,
        array_agg(obs_date order by peak_kw desc limit 1)[offset(0)] as peak_date
    from {{ ref('int_building_daily') }}
    group by 1, 2, 3
)

select
    m.building_id,
    m.site_id,
    m.month,
    extract(year from m.month) as year,
    m.days_observed,
    m.days_observed >= 25 as is_full_month,
    round(m.kwh, 1) as kwh,
    round(m.kwh / (m.days_observed * 24), 1) as avg_kw,
    round(m.peak_kw, 1) as peak_kw,
    m.peak_date,
    round(safe_divide(m.kwh / (m.days_observed * 24), m.peak_kw), 3) as load_factor,
    round(m.kwh * {{ var('energy_rate_per_kwh') }}, 2) as energy_cost_usd,
    round(m.peak_kw * {{ var('demand_rate_per_kw') }}, 2) as demand_cost_usd,
    round(
        m.kwh * {{ var('energy_rate_per_kwh') }} + m.peak_kw * {{ var('demand_rate_per_kw') }},
        2
    ) as total_cost_usd,
    b.primary_space_use,
    b.floor_area_sqft,
    b.has_thermal_meter
from monthly m
join {{ ref('stg_bdg2__buildings') }} b
    on m.building_id = b.building_id