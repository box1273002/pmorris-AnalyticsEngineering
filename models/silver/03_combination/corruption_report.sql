-- depends_on: {{ ref("stg_branches") }}, {{ ref("int_branches") }}, {{ ref("stg_items") }}, {{ ref("int_items") }}, {{ ref('stg_members') }}, {{ ref('int_members' )}}
with
    {% set tables = [
        ("branches", "branch_id"),
        ("members", "member_id"),
        ("items", "item_id"),
        ("loans", "loan_id"),
    ] %}
    {% set stages = ["bronze", "stg", "int"] %}

    {% for t, key in tables %}
        -- Get overlapping columns
        {% for i in range((stages | length) - 1) %}
            {% set current_stage = stages[i] %}
            {% set next_stage = stages[i + 1] %}
            {% set table_id = current_stage ~ "_" ~ t %}
            {% set current_names = (
                adapter.get_columns_in_relation(ref(current_stage ~ "_" ~ t))
                | map(attribute="name")
                | list
            ) %}
            {% set cols = (
                adapter.get_columns_in_relation(ref(next_stage ~ "_" ~ t))
                | selectattr("name", "in", current_names)
                | list
            ) %}

            joined_{{ table_id }} as
            {{ join_tables(current_stage ~ "_" ~ t, next_stage ~ "_" ~ t, key, cols) }},

            deduplicated_{{ table_id }} as (
                -- This is not correct (it doesn't match how they are select when
                -- really changed)
                select distinct on ({{ key }}_new) * from joined_{{ table_id }}
            ),

            changed_stats_{{ table_id }} as (
                {% for col in cols %}
                    select
                        '{{ col.name }}' as column_name,
                        count_if(
                            try_cast({{ col.name }}_prev as {{ col.data_type }})
                            is distinct from {{ col.name }}_new
                        ) as n_changed
                    from deduplicated_{{ table_id }}
                    union all
                {% endfor %}
                select
                    '_duplicates' as column_name,
                    count(*) - count(distinct r) as n_changed
                from {{ ref(current_stage ~ "_" ~ t) }} r
            ),
        {% endfor %}
    {% endfor %}
    combined as (
        {% for t, _ in tables %}
            {% for i in range((stages | length) - 1) %}
                select '{{ t }}' as table_name, '{{ stages[i + 1] }}' as stage, *
                from changed_stats_{{ stages[i] }}_{{ t }}
                {% if not loop.last %}
                    union all
                {% endif %}
            {% endfor %}
            {% if not loop.last %}
                union all
            {% endif %}
        {% endfor %}
    )
select *
from combined pivot (sum(n_changed) for stage in ('stg', 'int'))
order by table_name, column_name
