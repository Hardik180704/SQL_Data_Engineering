/*
================================================================================
CASE EXPRESSIONS — BRIEF NOTES FOR BEGINNERS
================================================================================

WHAT IS IT?

CASE is SQL's if/else. It checks conditions row by row and RETURNS
A VALUE depending on which condition matches first. It does not
change the table — it just produces a new value per row.

SYNTAX ANATOMY

    CASE                       -- starts the expression
        WHEN condition1 THEN value1   -- first match wins
        WHEN condition2 THEN value2   -- only checked if condition1 failed
        ELSE default_value            -- optional fallback
    END                        -- required closer! then give it an alias

HOW IT EVALUATES (top to bottom):

    - Conditions are checked IN ORDER; the FIRST true WHEN wins
      and the rest are never even looked at
    - So put the NULL / special cases FIRST, general ones after
    - If nothing matches and there is no ELSE -> the result is NULL

THREE RULES TO REMEMBER:

  1) Every branch (THEN/ELSE) must return the SAME TYPE
     (can't mix 'Low' with 5)
  2) Conditions can use ANY columns and operators
     (=, <, LIKE, IN, IS NULL, AND/OR...)
  3) CASE is an EXPRESSION, so it works anywhere a value works:
     in SELECT, WHERE, GROUP BY, ORDER BY — and even INSIDE
     aggregate functions like MEDIAN(CASE WHEN ...)

THE CLASSIC USES (each query below shows one):

  1) Bucketing numbers   -> turn salary ranges into 'Low'/'Medium'/'High'
  2) Handling NULLs      -> label missing data instead of losing rows
  3) Categorizing text   -> messy job titles -> clean standard labels
  4) Conditional aggregation -> CASE inside MEDIAN/COUNT to compute
     per-condition stats in ONE pass (like a mini pivot table)
  5) Chaining            -> a CASE that feeds another CASE (via a CTE)

TIP: the NULL check must come BEFORE any < or > comparison —
comparisons with NULL are never true, so 'Missing' would never show.
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. BUCKETING — turn a number into a label
--    The order trick: 'salary < 25' fails first WHEN, so second WHEN
--    really means "between 25 and 50" — no AND needed
-- ---------------------------------------------------------------------------

-- Bucket Salaries
-- < 25  = 'Low'
-- 25-50 = 'Medium'
-- > 50  = 'High'

SELECT
    job_title_short,
    salary_hour_avg,
    CASE
        WHEN salary_hour_avg < 25 THEN 'Low'
        WHEN salary_hour_avg < 50 THEN 'Medium'
        ELSE 'High'
    END AS salary_category
FROM job_postings_fact
WHERE salary_hour_avg IS NOT NULL
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. NULL HANDLING — catch missing values BEFORE the range checks,
--    otherwise NULL salaries would silently become NULL (no ELSE here)
-- ---------------------------------------------------------------------------

-- Handling Missing Data (Nulls)
-- Filter NULL salary values

SELECT
    job_title_short,
    salary_hour_avg,
    CASE
        WHEN salary_hour_avg IS NULL THEN 'Missing'
        WHEN salary_hour_avg < 25 THEN 'Low'
        WHEN salary_hour_avg < 50 THEN 'Medium'
        ELSE 'High'
    END AS salary_category
FROM job_postings_fact
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 3. TEXT CATEGORIZATION — combine two LIKE checks per branch to
--    classify messy job titles; ELSE catches everything else
-- ---------------------------------------------------------------------------

-- Categorizing Categorical Values
-- Classify the `job_title` column values as:
    -- 'Data Analyst'
    -- 'Data Engineer'
    -- 'Data Scientist'

SELECT
    job_title,
    CASE
        WHEN job_title LIKE '%Data%' AND job_title LIKE '%Analyst%' THEN 'Data Analyst'
        WHEN job_title LIKE '%Data%' AND job_title LIKE '%Engineer%' THEN 'Data Engineer'
        WHEN job_title LIKE '%Data%' AND job_title LIKE '%Scientist%' THEN 'Data Scientist'
        ELSE 'Other'
    END AS job_title_category,
    job_title_short
FROM job_postings_fact
ORDER BY RANDOM()
LIMIT 20;

-- ---------------------------------------------------------------------------
-- 4. CONDITIONAL AGGREGATION — CASE INSIDE an aggregate.
--    CASE returns the salary only for matching rows, NULL otherwise;
--    aggregates ignore NULLs, so each MEDIAN sees only its own bucket.
--    One query, two per-condition medians — no self-join needed
-- ---------------------------------------------------------------------------

-- Conditional Aggregation
-- Calculate Median Salaries for Different Buckets
    -- < $100K
    -- >= $100K

SELECT
    job_title_short,
    COUNT(*) AS total_postings,
    MEDIAN(
        CASE
            WHEN salary_year_avg < 100_000 THEN salary_year_avg
        END
    ) AS median_low_salary,
    MEDIAN(
        CASE
            WHEN salary_year_avg >= 100_000 THEN salary_year_avg
        END
    ) AS median_high_salary
FROM job_postings_fact
WHERE salary_year_avg IS NOT NULL
GROUP BY job_title_short;

-- ---------------------------------------------------------------------------
-- 5. CHAINED CASE (Final Example) — first CASE standardizes the salary
--    (yearly, or hourly * 2080 = 40h/week * 52 weeks) inside a CTE;
--    the second CASE then buckets that cleaned value. Doing it in two
--    steps keeps each CASE readable
-- ---------------------------------------------------------------------------

-- Final Example: Conditional Calculations
-- Compute a standardized_salary using yearly salary and adjusted hourly salary (e.g. 2080 hours/year)
-- Categorize salaries into tiers of:
    -- < 75K 'Low'
    -- 75K - 150K 'Medium'
    -- >= 150K 'High'

WITH salaries AS (
    SELECT
        job_title_short,
        salary_hour_avg,
        salary_year_avg,
        CASE
            WHEN salary_year_avg IS NOT NULL THEN salary_year_avg
            WHEN salary_hour_avg IS NOT NULL THEN salary_hour_avg*2080
        END AS standardized_salary
    FROM
        job_postings_fact
)

SELECT
    *,
    CASE
        WHEN standardized_salary IS NULL THEN 'Missing'
        WHEN standardized_salary < 75_000 THEN 'Low'
        WHEN standardized_salary < 150_000 THEN 'Medium'
        ELSE 'High'
    END AS salary_bucket
FROM salaries
LIMIT 10;
