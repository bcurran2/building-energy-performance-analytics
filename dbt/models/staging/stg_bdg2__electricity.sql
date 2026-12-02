{{ config(materialized='table') }}

{% set site_names = var('sites') %}
{% set building_cols = [] %}

{% if execute %}
    {% for col in adapter.get_columns_in_relation(source('bdg2_raw', 'electricity')) %}
        {% if col.name != 'timestamp' and col.name.split('_')[0] in site_names %}
            {% do building_cols.append('`' ~ col.name ~ '`') %}
        {% endif %}
    {% endfor %}
{% endif %}

select
    `timestamp` as observed_at,
    building_id,
    split(building_id, '_')[offset(0)] as site_id,
    kwh
from (
    select `timestamp`, {{ building_cols | join(', ') }}
    from {{ source('bdg2_raw', 'electricity') }}
)
unpivot (kwh for building_id in ({{ building_cols | join(', ') }}))