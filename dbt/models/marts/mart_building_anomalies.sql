{% set threshold = var('anomaly_threshold_pct', 0.10) %}

with base as (
    select
        building_id,
        site_id,
        primary_space_use,
        floor_area_sqft,
        has_thermal_meter,
        fit_quality,
        weather_driven_share,
        matched_days,
        actual_2016_kwh,
        actual_2017_kwh,
        raw_change_kwh,
        raw_change_pct,
        weather_effect_kwh,
        underlying_change_kwh,
        safe_divide(underlying_change_kwh, actual_2016_kwh) as underlying_change_ratio
    from {{ ref('mart_building_yoy') }}
)

select
    *,
    case
        when fit_quality not in ('good', 'fair') then 'Low Confidence Fit'
        when underlying_change_ratio >= {{ threshold }} then 'Unexplained Increase'
        when underlying_change_ratio <= -{{ threshold }} then 'Unexplained Decrease'
        else 'Within Normal Range'
    end as anomaly_status,
    rank() over (
        partition by site_id
        order by abs(underlying_change_kwh) desc
    ) as site_rank_by_underlying_change
from base