with daily as (
    select
        building_id,
        site_id,
        date_trunc(obs_date, month) as month,
        extract(year from obs_date) as year,
        extract(month from obs_date) as month_number,
        actual_kwh,
        expected_kwh,
        in_baseline_range
    from {{ source('model_outputs', 'daily_expected') }}
)

select
    building_id,
    site_id,
    month,
    year,
    month_number,
    count(*) as days_observed,
    countif(in_baseline_range) as days_in_baseline_range,
    sum(actual_kwh) as actual_kwh,
    sum(expected_kwh) as expected_kwh,
    safe_divide(sum(actual_kwh), count(*)) as actual_kwh_per_day,
    safe_divide(sum(expected_kwh), count(*)) as expected_kwh_per_day
from daily
group by building_id, site_id, month, year, month_number