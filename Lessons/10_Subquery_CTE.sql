/*
================================================================================
SUBQUERIES & CTEs — NOTES FOR BEGINNERS
================================================================================

WHAT IS A SUBQUERY?

A query inside another query. The inner query runs FIRST, and its
result feeds the outer query. Think of it as "first build a smaller,
filtered table, then run your real query on it".

Simple analogy: instead of asking one huge question, you answer a
small question first ("which jobs have a salary?"), then ask your
real question against that smaller answer.

WHERE CAN A SUBQUERY LIVE? (the 3 placements)

  1) In SELECT   -> a per-row lookup value
     "next to each salary, also show the overall market median"
     (must return exactly ONE value per row)

  2) In FROM     -> a staged/derived table to build on
     "first pick only remote jobs, THEN aggregate them"
     (must have an alias; this is the most common placement)

  3) In HAVING/WHERE -> a filter value computed on the fly
     "keep only titles whose median beats the overall median"

WHY CTEs EXIST (WITH ... AS)

A CTE (Common Table Expression) is just a subquery with a NAME.
Instead of nesting queries like onions, you define each step at the
top and refer to it below:

    WITH step1 AS ( ... ),
         step2 AS ( ... )
    SELECT ... FROM step1 JOIN step2 ...

CTE advantages over raw subqueries:
  - READABLE: logic reads top-to-bottom like a recipe
  - REUSABLE: define once, reference many times
  - SELF-JOINABLE: a CTE can be joined to ITSELF (impossible with
    an inline subquery!) — see the remote-vs-onsite example below
  - Composeable: step2 can use step1's output

WHEN TO USE WHICH?
  - Tiny, one-off value lookup -> subquery is fine
  - Multi-step logic, anything reused -> CTE
  (DuckDB even lets CTEs be referenced more than once without
   recomputing, and supports QUALIFY for window filters)

MENTAL MODEL:
  subquery in FROM  = "a temp table built on the fly"
  CTE               = "a named temp view for this one query"
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. THE SAME LOGIC, TWICE — first as a raw subquery...
--    Inner query (rows with any salary) runs first,
--    outer query just selects from its result
-- ---------------------------------------------------------------------------

-- Subquery
SELECT 
    *
FROM
    (
      SELECT
        *
      FROM
        job_postings_fact
      WHERE
        salary_year_avg IS NOT NULL
        OR salary_hour_avg IS NOT NULL
    )
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. ...then as a CTE — identical result, but named and reusable.
--    'valid_salaries' behaves like a table for the rest of this query
-- ---------------------------------------------------------------------------

-- CTE
WITH valid_salaries AS (
    SELECT
      *
    FROM
      job_postings_fact
    WHERE
      salary_year_avg IS NOT NULL
      OR salary_hour_avg IS NOT NULL
)
SELECT *
FROM valid_salaries;

-- ---------------------------------------------------------------------------
-- 3. SUBQUERY IN SELECT — a per-row lookup.
--    The subquery returns ONE number (the market median) and it is
--    attached to every row, so you can compare each salary to the market
-- ---------------------------------------------------------------------------

-- Scenario 1 - Subquery in `SELECT`
-- Show each job's salary next to the overall market median:
SELECT
    job_title_short,
    salary_year_avg,
    (
        SELECT MEDIAN(salary_year_avg)
        FROM job_postings_fact
    ) AS market_median_salary
FROM job_postings_fact
WHERE salary_year_avg IS NOT NULL
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 4. SUBQUERY IN FROM — stage a smaller table first ("clean_jobs"),
--    then aggregate it. One value in SELECT (market median) plus a
--    FROM subquery: the classic "build then analyze" pattern
-- ---------------------------------------------------------------------------

-- Scenario 2 - Subquery in `FROM`
-- Stage only jobs that are remote before aggregating to determine the remote median salary per job:
SELECT
    job_title_short,
    MEDIAN(salary_year_avg) AS median_salary,
    (
        SELECT MEDIAN(salary_year_avg)
        FROM job_postings_fact
        WHERE job_work_from_home = TRUE
    ) AS market_remote_median_salary
FROM (
    SELECT
        job_title_short,
        salary_year_avg
    FROM
        job_postings_fact
    WHERE
        job_work_from_home = TRUE
) AS clean_jobs
GROUP BY job_title_short
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 5. SUBQUERY IN HAVING — filter GROUPS by a computed value.
--    Here: keep only titles whose median salary beats the overall
--    remote median (computed by the subquery)
-- ---------------------------------------------------------------------------

-- Scenario 3 - Subquery in `HAVING`
-- Keep only job titles whose median salary is above the overall median:
SELECT
    job_title_short,
    MEDIAN(salary_year_avg) AS median_salary,
    (
        SELECT MEDIAN(salary_year_avg)
        FROM job_postings_fact
        WHERE job_work_from_home = TRUE
    ) AS market_remote_median_salary
FROM (
    SELECT
        job_title_short,
        salary_year_avg
    FROM
        job_postings_fact
    WHERE
        job_work_from_home = TRUE
) AS clean_jobs
GROUP BY job_title_short
HAVING MEDIAN(salary_year_avg) > (
    SELECT MEDIAN(salary_year_avg)
    FROM job_postings_fact
    WHERE job_work_from_home = TRUE
)
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 6. THE CTE SUPERPOWER — SELF-JOINING.
--    'title_median' holds one median per (title, remote/onsite).
--    Joining the CTE TO ITSELF puts the remote and onsite medians
--    for the SAME title side by side, so the difference is one
--    subtraction. This is impossible with an inline subquery —
--    you would have to repeat the whole aggregation twice
-- ---------------------------------------------------------------------------

-- CTE Example
-- Compare how much more (or less) remote roles pay compared to onsite roles for each job title.
-- Use a CTE to calculate the median salary by title and work arrangement, then compare those medians.
WITH title_median AS (
    SELECT
        job_title_short,
        job_work_from_home,
        MEDIAN(salary_year_avg)::INT AS median_salary
    FROM
        job_postings_fact
    WHERE
        job_country = 'United States'
    GROUP BY
        job_title_short,
        job_work_from_home
)
SELECT
    r.job_title_short,
    r.median_salary AS remote_median_salary,
    o.median_salary AS onsite_median_salary,
    (r.median_salary - o.median_salary) AS remote_premium
FROM title_median AS r
INNER JOIN title_median AS o
    ON r.job_title_short = o.job_title_short
WHERE r.job_work_from_home = TRUE
  AND o.job_work_from_home = FALSE
ORDER BY remote_premium DESC;
