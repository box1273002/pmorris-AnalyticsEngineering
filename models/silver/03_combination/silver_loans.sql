select *
from {{ ref("int_loans") }} l
join {{ ref("int_items") }} i on l.item_id = i.item_id
join {{ ref("int_members") }} m on l.member_id = m.member_id
join {{ ref("int_branches") }} b on l.branch_id = b.branch_id
