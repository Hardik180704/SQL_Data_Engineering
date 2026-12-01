/*
================================================================================
WINDOW FUNCTIONS — NOTES FOR BEGINNERS
================================================================================

WHAT IS A WINDOW FUNCTION?

A window function calculates something across a group of related rows,
BUT — unlike GROUP BY — it does NOT squash those rows into one.
Every row stays in the output, and the calculation rides along as an
extra column. It "looks through a window" of related rows and computes.

    GROUP BY : many rows -> ONE summary row            (detail is lost)
    WINDOW   : many rows -> SAME rows + summary column (detail is kept)

Simple analogy:
- GROUP BY = a school report card: ONE average grade per class.
- Window function = every student keeps their row, with the class
  average (or their rank) written next to them.

SYNTAX ANATOMY

    function_name() OVER (
        PARTITION BY column    -- optional: split rows into groups ("windows")
        ORDER BY column        -- optional: order rows inside each group
        ROWS BETWEEN ... AND … -- optional: use only a slice of the window
    )

- OVER()       : required. Empty OVER() = the WHOLE table is one window.
- PARTITION BY : like GROUP BY, but rows are NOT collapsed. Each partition
                 gets its own separate calculation (e.g. per job title).
- ORDER BY     : gives rows a sequence inside the window. Needed for
                 ranking, navigation (LAG/LEAD) and running totals.
- Frame        : e.g. ROWS BETWEEN 3 PRECEDING AND CURRENT ROW — makes
                 rolling/moving calculations possible.

================================================================================
THE 3 FAMILIES OF WINDOW FUNCTIONS (with everyday use cases)
================================================================================

1) AGGREGATE — do math over the window, keep every row
   AVG()          -> "How does MY salary compare to the average salary
                      of my job title?"
   MAX()          -> "What is the highest salary in my job title?"
   MIN()          -> "What is the lowest salary in my job title?"
   SUM()          -> "Running total of postings day by day"
   COUNT()        -> "How many postings share my job title?"

2) ROW & RANK — give every row a number based on its position in ORDER BY
   ROW_NUMBER()   -> 1,2,3,4... unique even for ties
                     "Number rows; pick exactly ONE row per group"
   RANK()         -> 1,2,2,4 (ties share a rank, then a GAP)
                     "Competition ranking: two 2nd places, next is 4th"
   DENSE_RANK()   -> 1,2,2,3 (ties share a rank, NO gaps)
                     "Leaderboard: next rank is simply +1"
   PERCENT_RANK() -> 0..1, how far down the list each row sits
                     "Am I in the top 10% of earners?"
   NTILE(n)       -> spread rows into n equal buckets
                     "Which salary quartile is this job in?"

3) NAVIGATION — grab a value from ANOTHER row in the same window
   LAG(column)    -> value of the PREVIOUS row
                     "What was this company's previous posting salary?"
   LEAD(column)   -> value of the NEXT row
                     "What did the company post after this job?"
   FIRST_VALUE()  -> value of the first row in the window
                     "Show the top salary of my job title on every row"
   LAST_VALUE()   -> value of the last row in the window
                     "Show the latest salary so far"
   NTH_VALUE()    -> value of the n-th row in the window
                     "Show the 2nd-highest salary in this window"

GOTCHA — LAST_VALUE() trap:
The default frame is "RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW",
so LAST_VALUE() only sees rows UP TO the current row (it usually just
returns the current row!). To get the TRUE last value, widen the frame:
    LAST_VALUE(x) OVER (ORDER BY ... ROWS BETWEEN UNBOUNDED PRECEDING
                        AND UNBOUNDED FOLLOWING)

EXECUTION NOTE:
Window functions are computed at the SELECT step (after GROUP BY/HAVING,
before ORDER BY/LIMIT) — see 04_Order_Execution.sql. That is why you
cannot use them inside WHERE.
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. AGGREGATE FAMILY
-- ---------------------------------------------------------------------------

-- GROUP BY for comparison: detail rows are LOST
SELECT
    job_title_short,
    COUNT(*) AS job_count
FROM
    job_postings_fact
GROUP BY
    job_title_short;

-- Same count as a WINDOW: every posting row is KEPT,
-- each row now shows how many postings share its job title
SELECT
    job_id,
    job_title_short,
    COUNT(*) OVER (PARTITION BY job_title_short) AS job_count
FROM
    job_postings_fact;

-- AVG() — each posting vs the average hourly salary of its
-- job title + company combo
SELECT
    job_id,
    job_title_short,
    company_id,
    salary_hour_avg,
    AVG(salary_hour_avg) OVER (
        PARTITION BY job_title_short, company_id
    )
FROM
    job_postings_fact
WHERE 
    salary_hour_avg IS NOT NULL
ORDER BY
    RANDOM()
LIMIT 10;

-- MIN() — the lowest hourly salary within each job title
SELECT
    job_title_short,
    salary_hour_avg,
    MIN(salary_hour_avg) OVER (
        PARTITION BY job_title_short
    ) AS min_hourly_in_title
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
LIMIT 10;

-- SUM() with a frame — RUNNING TOTAL of job postings over time
SELECT
    job_posted_date::DATE          AS posted_date,
    COUNT(*)                       AS daily_postings,
    SUM(COUNT(*)) OVER (
        ORDER BY job_posted_date::DATE
    ) AS running_total_postings
FROM job_postings_fact
GROUP BY posted_date
ORDER BY posted_date
LIMIT 10;

-- MAX() with PARTITION BY + ORDER BY — running max hourly salary
-- per job title (best salary seen SO FAR for that title)
SELECT
    job_posted_date,
    job_title_short,
    salary_hour_avg,
    MAX(salary_hour_avg) OVER (
        PARTITION BY job_title_short
        ORDER BY job_posted_date
    ) AS running_max_hourly_by_title
FROM
    job_postings_fact
WHERE 
    salary_hour_avg IS NOT NULL AND
    job_title_short = 'Data Engineer'
ORDER BY
    job_title_short,
    job_posted_date
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. ROW & RANK FAMILY
-- ---------------------------------------------------------------------------

-- RANK() overall — highest hourly salaries get rank 1, 2, 3...
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    RANK() OVER (
        ORDER BY salary_hour_avg DESC
    ) AS rank_hourly_salary
FROM
    job_postings_fact
WHERE 
    salary_hour_avg IS NOT NULL
LIMIT 10;

-- ROW_NUMBER() vs RANK() vs DENSE_RANK() — see how they treat TIES
-- (identical salary_hour_avg values appear with rank 2 twice):
--   ROW_NUMBER : 1,2,3,4  (forces a unique number even for ties)
--   RANK       : 1,2,2,4  (ties share, gap afterwards)
--   DENSE_RANK : 1,2,2,3  (ties share, no gap)
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    ROW_NUMBER() OVER (ORDER BY salary_hour_avg DESC) AS row_num,
    RANK()       OVER (ORDER BY salary_hour_avg DESC) AS rank_num,
    DENSE_RANK() OVER (ORDER BY salary_hour_avg DESC) AS dense_rank_num
FROM
    job_postings_fact
WHERE 
    salary_hour_avg IS NOT NULL
ORDER BY
    salary_hour_avg DESC
LIMIT 15;

-- PERCENT_RANK() — 0 = best row, 1 = worst row.
-- Filter-ready: percent_rank <= 0.1 means "top 10%"
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    ROUND(PERCENT_RANK() OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
    ), 2) AS pct_rank_in_title
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
ORDER BY pct_rank_in_title
LIMIT 10;

-- NTILE(4) — split each job title's salaries into 4 quartiles.
-- Bucket 1 = top-paying quarter, bucket 4 = lowest quarter
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    NTILE(4) OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
    ) AS salary_quartile
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
ORDER BY job_title_short, salary_quartile
LIMIT 15;

-- ROW_NUMBER() — generating a new sequential ID (e.g. a clean job_id)
SELECT 
    *,
    ROW_NUMBER() OVER (
        ORDER BY job_posted_date
    ) AS new_job_id
FROM
    job_postings_fact
ORDER BY
    job_posted_date
LIMIT 20;

-- Classic use case: pick exactly the #1 posting per job title
-- (window function in a subquery, then filter rank = 1)
SELECT
    job_title_short,
    job_id,
    salary_hour_avg
FROM (
    SELECT
        job_id,
        job_title_short,
        salary_hour_avg,
        ROW_NUMBER() OVER (
            PARTITION BY job_title_short
            ORDER BY salary_hour_avg DESC
        ) AS rn
    FROM job_postings_fact
    WHERE salary_hour_avg IS NOT NULL
) AS ranked
WHERE rn = 1
ORDER BY salary_hour_avg DESC;

-- DuckDB bonus: QUALIFY filters window results directly —
-- same result as the subquery above, one line shorter
SELECT
    job_id,
    job_title_short,
    salary_hour_avg
FROM job_postings_fact
WHERE salary_hour_avg IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY job_title_short
    ORDER BY salary_hour_avg DESC
) = 1
ORDER BY salary_hour_avg DESC;

-- ---------------------------------------------------------------------------
-- 3. NAVIGATION FAMILY
-- ---------------------------------------------------------------------------

-- LAG() — look ONE row BACK. Here: previous salary posted by the
-- same company, and the change vs the current posting
SELECT
    job_id,
    company_id,
    job_title,
    job_title_short,
    job_posted_date,
    salary_year_avg,
    LAG(salary_year_avg) OVER (
        PARTITION BY company_id
        ORDER BY job_posted_date, job_id
    ) AS previous_posting_salary,
    -- Calculate the difference between the current and previous salary
    salary_year_avg - LAG(salary_year_avg) OVER (
        PARTITION BY company_id
        ORDER BY job_posted_date, job_id
    ) AS salary_change
FROM job_postings_fact
WHERE salary_year_avg IS NOT NULL
ORDER BY company_id, job_posted_date, job_id
LIMIT 60;

-- LEAD() — look ONE row AHEAD. Here: the NEXT salary the same
-- company posted, and the change from the current one
SELECT
    job_id,
    company_id,
    job_title,
    job_title_short,
    job_posted_date,
    salary_year_avg,
    LEAD(salary_year_avg) OVER (
        PARTITION BY company_id
        ORDER BY job_posted_date
    ) AS next_posting_salary,
    salary_year_avg - LEAD(salary_year_avg) OVER (
        PARTITION BY company_id
        ORDER BY job_posted_date
    ) AS salary_change
FROM
    job_postings_fact
WHERE salary_year_avg IS NOT NULL
ORDER BY company_id, job_posted_date
LIMIT 60;

-- FIRST_VALUE() — the highest hourly salary in each job title,
-- repeated on every row (easy side-by-side comparison)
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    FIRST_VALUE(salary_hour_avg) OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
    ) AS top_hourly_in_title
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
LIMIT 10;

-- LAST_VALUE() — THE FRAME TRAP IN ACTION:
-- with the default frame it just returns the CURRENT row's value,
-- so widen the frame to actually reach the last row of the window
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    LAST_VALUE(salary_hour_avg) OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
    ) AS trap_current_row,
    LAST_VALUE(salary_hour_avg) OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS true_last_value_lowest_salary
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
LIMIT 10;

-- NTH_VALUE() — the 2nd-highest hourly salary in each job title
SELECT
    job_id,
    job_title_short,
    salary_hour_avg,
    NTH_VALUE(salary_hour_avg, 2) OVER (
        PARTITION BY job_title_short
        ORDER BY salary_hour_avg DESC
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS second_best_hourly
FROM
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL
LIMIT 10;
