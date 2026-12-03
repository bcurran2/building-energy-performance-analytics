{% set shift = var('setpoint_shift_f', 2) %}

with days as (
    select
        d.building_id,
        d.actual_kwh,
        d.avg_temp_f,
        b.cdd_coef,
        b.hdd_coef,
        b.cooling_base_f,
        b.heating_base_f
    from {{ source('model_outputs', 'daily_expected') }} d
    join {{ source('model_outputs', 'baseline_models') }} b
        on d.building_id = b.building_id
    where d.period = 'comparison'
),

per_building as (
    select
        building_id,
        count(*) as days_modeled,
        sum(actual_kwh) as actual_kwh,
        sum(cdd_coef * greatest(avg_temp_f - cooling_base_f, 0)) as cooling_kwh_current,
        sum(cdd_coef * greatest(avg_temp_f - (cooling_base_f + {{ shift }}), 0)) as cooling_kwh_shifted,
        sum(hdd_coef * greatest(heating_base_f - avg_temp_f, 0)) as heating_kwh_current,
        sum(hdd_coef * greatest((heating_base_f - {{ shift }}) - avg_temp_f, 0)) as heating_kwh_shifted
    from days
    group by building_id
)

select
    p.building_id,
    b.site_id,
    b.primary_space_use,
    b.floor_area_sqft,
    b.has_thermal_meter,
    {{ shift }} as setpoint_shift_f,
    p.days_modeled,
    p.actual_kwh,
    p.cooling_kwh_current - p.cooling_kwh_shifted as cooling_savings_kwh,
    p.heating_kwh_current - p.heating_kwh_shifted as heating_savings_kwh,
    (p.cooling_kwh_current - p.cooling_kwh_shifted)
        + (p.heating_kwh_current - p.heating_kwh_shifted) as total_savings_kwh,
    safe_divide(
        (p.cooling_kwh_current - p.cooling_kwh_shifted)
            + (p.heating_kwh_current - p.heating_kwh_shifted),
        p.actual_kwh
    ) as savings_pct_of_actual,
    ((p.cooling_kwh_current - p.cooling_kwh_shifted)
        + (p.heating_kwh_current - p.heating_kwh_shifted))
        * {{ var('energy_rate_per_kwh') }} as savings_usd
from per_building p
join {{ ref('stg_bdg2__buildings') }} b
    on p.building_id = b.building_id