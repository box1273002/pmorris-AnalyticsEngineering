{% macro join_tables(prev, new, key, cols) %}
    (
        select
            {% for col in cols %}
                prev.{{ col.name }} as {{ col.name }}_prev,
                new.{{ col.name }} as {{ col.name }}_new{{ "," if not loop.last }}
            {% endfor %}
        from {{ ref(prev) }} prev
        left join {{ ref(new) }} new on prev.{{ key }} = new.{{ key }}
    )
{% endmacro %}
