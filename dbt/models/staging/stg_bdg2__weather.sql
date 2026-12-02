select
    site_id,
    `timestamp` as observed_at,
    airTemperature as air_temp_c,
    round(airTemperature * 9 / 5 + 32, 2) as air_temp_f,
    dewTemperature as dew_temp_c,
    cloudCoverage as cloud_coverage,
    precipDepth1HR as precip_1hr_mm,
    windSpeed as wind_speed_ms
from {{ source('bdg2_raw', 'weather') }}
where site_id in ({{ site_list() }})