select *
from
    {{
        dbt_utils.union_relations(
            relations=[ref("raw_loans_2025_H1"), ref("raw_loans_2025_H2")]
        )
    }}
