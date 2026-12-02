{% macro site_list() %}
{%- for s in var('sites') -%}'{{ s }}'{%- if not loop.last %}, {% endif -%}{%- endfor -%}
{% endmacro %}