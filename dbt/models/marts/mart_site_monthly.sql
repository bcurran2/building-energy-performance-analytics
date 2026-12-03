with energy as (
    select
        site_id,
        date_trunc(obs_date, month) as month,
        count(distinct building_id) as buildings,
        count(*) as building_days,
        sum(actual_kwh) / count(*) as actual_kwh_per_building_day,
        sum(expected_kwh) / count(*) as expected_kwh_per_building_day
    from {{ source('model_outputs', 'daily_expected') }}
    group by 1, 2
),

weather as (
    select
        site_id,
        date_trunc(obs_date, month) as month,
        avg(avg_temp_f) as avg_temp_f,
        sum(cdd) as cooling_degree_days_74,
        sum(hdd) as heating_degree_days_68
    from {{ ref('int_weather_daily') }}
    group by 1, 2
)

select
    e.site_id,
    e.month,
    extract(year from e.month) as year,
    extract(month from e.month) as month_number,
    e.buildings,
    e.building_days,
    round(e.actual_kwh_per_building_day, 1) as actual_kwh_per_building_day,
    round(e.expected_kwh_per_building_day, 1) as expected_kwh_per_building_day,
    round(w.avg_temp_f, 1) as avg_temp_f,
    round(w.cooling_degree_days_74, 1) as cooling_degree_days_74,
    round(w.heating_degree_days_68, 1) as heating_degree_days_68
from energy e
left join weather w
    on e.site_id = w.site_id
    and e.month = w.month