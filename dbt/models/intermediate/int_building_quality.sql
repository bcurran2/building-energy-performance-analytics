with daily as (
    select
        building_id,
        site_id,
        countif(hours_observed = 24 and extract(year from obs_date) = 2016) as complete_days_2016,
        countif(hours_observed = 24 and extract(year from obs_date) = 2017) as complete_days_2017,
        countif(hours_observed = 24 and kwh <= 0) as zero_days,
        avg(if(hours_observed = 24, kwh, null)) as avg_daily_kwh
    from {{ ref('int_electricity_daily') }}
    group by 1, 2
)

select
    building_id,
    site_id,
    complete_days_2016,
    complete_days_2017,
    round(complete_days_2016 / 366, 3) as coverage_2016,
    round(complete_days_2017 / 365, 3) as coverage_2017,
    zero_days,
    round(avg_daily_kwh, 1) as avg_daily_kwh,
    (
        complete_days_2016 >= 200
        and complete_days_2017 >= 270
        and zero_days / nullif(complete_days_2016 + complete_days_2017, 0) < 0.1
        and avg_daily_kwh > 0
    ) as is_usable
from daily