select
    building_id,
    site_id,
    primaryspaceusage as primary_space_use,
    sub_primaryspaceusage as sub_primary_space_use,
    safe_cast(sqm as float64) as floor_area_sqm,
    safe_cast(sqft as float64) as floor_area_sqft,
    safe_cast(lat as float64) as lat,
    safe_cast(lng as float64) as lng,
    timezone,
    safe_cast(safe_cast(yearbuilt as float64) as int64) as year_built,
    safe_cast(safe_cast(numberoffloors as float64) as int64) as number_of_floors,
    heatingtype as heating_type,
    coalesce(electricity = 'Yes', false) as has_electricity,
    coalesce(chilledwater = 'Yes', false) as has_chilled_water,
    coalesce(steam = 'Yes', false) as has_steam,
    coalesce(hotwater = 'Yes', false) as has_hot_water,
    coalesce(gas = 'Yes', false) as has_gas,
    (
        coalesce(chilledwater = 'Yes', false)
        or coalesce(steam = 'Yes', false)
        or coalesce(hotwater = 'Yes', false)
        or coalesce(gas = 'Yes', false)
    ) as has_thermal_meter
from {{ source('bdg2_raw', 'buildings') }}
where site_id in ({{ site_list() }})