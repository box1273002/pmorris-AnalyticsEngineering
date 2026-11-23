with

    source as (select * from {{ ref("stg_loans") }}),
    filtered as (
        select
            s.* exclude(loan_date, due_date, return_date, fine_charged),

            -- DATE VALIDATIONS
            -- Date must be given 1. after branch opened,
            -- 2. after member joined, 3. not in the future
            coalesce(
                extract(year from loan_date) < b.opened_year
                or loan_date > current_date
                or loan_date < m.join_date,
                false
            ) as impossible_loan_date,

            -- It is impossible for a book to be due at the same date or before it is
            -- given out.
            coalesce(loan_date >= due_date, false) as due_before_loaned,

            -- It is impossible for a book to be return before it is given out.
            coalesce(loan_date > return_date, false) as returned_before_loaned,
            not (
                impossible_loan_date or due_before_loaned or returned_before_loaned
            ) as valid_dates,

            case when valid_dates then loan_date else null end as loan_date,
            case when valid_dates then due_date else null end as due_date,
            case when valid_dates then return_date else null end as return_date,

            -- Fine Charged
            -- If the fine_charged cost is below zero it likely mean its "-£1.50" is
            -- the value change of the members account, so abs.
            coalesce(fine_charged < 0, false) as negative_fine,

            -- If the book is returned but fine_charged is missing it likely means
            -- no fine was charged, will be filled with 0.
            (fine_charged is null and is_returned is true) as returned_missing_fine,

            case
                when returned_missing_fine
                then 0

                when fine_charged < 0
                then abs(fine_charged)

                else fine_charged
            end as fine_charged,

        from source s
        -- Used in validating the loan date
        left join
            (select branch_id, opened_year from {{ ref("int_branches") }}) b
            on s.branch_id = b.branch_id
        left join
            (select member_id, join_date from {{ ref("int_members") }}) m
            on s.member_id = m.member_id
        where
            (loan_id is not null)
            and (s.branch_id in (select branch_id from {{ ref("int_branches") }}))
            and (s.member_id in (select member_id from {{ ref("int_members") }}))
            and (item_id in (select item_id from {{ ref("int_items") }}))
    ),

    -- Picks a row an id at random as there isn't much else we can do.
    -- TODO pick the most complete column
    deduplicated as (
        select * from filtered qualify row_number() over (partition by loan_id) = 1
    )

select *
from deduplicated
