with paired as (
    select
        a.building_id,
        a.site_id,
        a.actual_kwh as actual_2016,
        a.expected_kwh as expected_2016,
        b.actual_kwh as actual_2017,
        b.expected_kwh as expected_2017
    from {{ source('model_outputs', 'daily_expected') }} a
    join {{ source('model_outputs', 'daily_expected') }} b
        on a.building_id = b.building_id
        and extract(month from a.obs_date) = extract(month from b.obs_date)
        and extract(day from a.obs_date) = extract(day from b.obs_date)
    where a.period = 'baseline'
        and b.period = 'comparison'
        and a.in_baseline_range
        and b.in_baseline_range
),

totals as (
    select
        building_id,
        site_id,
        count(*) as matched_days,
        sum(actual_2016) as actual_2016_kwh,
        sum(actual_2017) as actual_2017_kwh,
        sum(expected_2016) as expected_2016_kwh,
        sum(expected_2017) as expected_2017_kwh
    from paired
    group by 1, 2
    having count(*) >= 100
)

select
    t.building_id,
    t.site_id,
    b.primary_space_use,
    b.floor_area_sqft,
    b.has_thermal_meter,
    m.fit_quality,
    m.weather_driven_share,
    t.matched_days,
    t.actual_2016_kwh,
    t.actual_2017_kwh,
    t.actual_2017_kwh - t.actual_2016_kwh as raw_change_kwh,
    (t.actual_2017_kwh - t.actual_2016_kwh) / t.actual_2016_kwh as raw_change_pct,
    t.expected_2017_kwh - t.expected_2016_kwh as weather_effect_kwh,
    (t.actual_2017_kwh - t.expected_2017_kwh) - (t.actual_2016_kwh - t.expected_2016_kwh) as underlying_change_kwh,
    ((t.actual_2017_kwh - t.expected_2017_kwh) - (t.actual_2016_kwh - t.expected_2016_kwh)) / t.actual_2016_kwh as underlying_change_pct
from totals t
join {{ ref('stg_bdg2__buildings') }} b
    on t.building_id = b.building_id
join {{ source('model_outputs', 'baseline_models') }} m
    on t.building_id = m.building_id