/*
================================================================================
TEXT, NULL & CLEANUP FUNCTIONS — NOTES FOR BEGINNERS
================================================================================

PART A — TEXT FUNCTIONS (string cleanup toolbox)

  CHAR_LENGTH(s)    how many characters are in the string
  LOWER(s)/UPPER(s) force lowercase/uppercase -> makes text comparable
  LEFT(s, n)        first n characters
  RIGHT(s, n)       last n characters
  SUBSTRING(s, start, n)  n characters starting at position "start" (1-based)
  CONCAT(a, b, ...) glue strings together (|| does the same, shorter)
  TRIM(s)           remove spaces from both ends -> "invisible" spaces
                    break matches and are a classic dirty-data trap
  REPLACE(s, from, to)  swap every occurrence of "from" with "to"
  REGEXP_REPLACE(s, pattern, to)  same idea, but with a regex pattern
                    -> powerful for extracting emails, codes, etc.

PART B — WHAT IS NULL? (the most important idea in this file)

  NULL means "unknown / missing value".
  It is NOT 0, NOT an empty string '' — it is the ABSENCE of a value.

  The three rules of NULL:

  1) Any comparison with NULL gives NULL (unknown), even this:
        NULL = NULL   ->  NULL   (not TRUE!)
     Because "is unknown equal to unknown?" has no answer.
     That is why you must write:
        WHERE col IS NULL  /  WHERE col IS NOT NULL
     and NEVER:  WHERE col = NULL

  2) NULL spreads through arithmetic like a stain:
        5 + NULL  ->  NULL
     One missing value makes the whole calculation missing.

  3) Aggregates IGNORE NULLs:
        AVG(salary) averages only the non-NULL salaries
        COUNT(*) counts ROWS, COUNT(col) counts non-NULL values only

  THE CLEANUP FUNCTIONS:

  NULLIF(a, b)   -> returns NULL if a equals b, otherwise returns a
                    Use it to turn "fake values" into real NULLs.
                    NULLIF(0, 0) -> NULL    NULLIF(5, 0) -> 5
                    Classic use: a salary of 0 really means "missing",
                    so convert it:  NULLIF(salary, 0)
                    (Also the standard trick to avoid divide-by-zero:
                     x / NULLIF(y, 0)  ->  returns NULL instead of crashing)

  COALESCE(v1, v2, ...) -> returns the FIRST non-NULL value in the list.
                    Think of it as a fallback chain:
                    COALESCE(yearly_salary, hourly_salary * 2080, 0)
                    = "use yearly; if missing, use hourly converted;
                       if that is missing too, use 0"
                    (DuckDB also has IFNULL(x, y) / NVL(x, y) — these are
                     just COALESCE with exactly two arguments.)

  HOW THEY TEAM UP:
        NULLIF turns fake values into NULL  ->  COALESCE fills NULLs
        with a sensible fallback            ->  clean, trustworthy data
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. TEXT FUNCTIONS — one-liners to see what each does
-- ---------------------------------------------------------------------------

SELECT CHAR_LENGTH('SQL');              -- 3

SELECT LOWER('SQL');                    -- sql

SELECT UPPER('Sql');                    -- SQL

SELECT LEFT('SQL', 2);                  -- SQ

SELECT RIGHT('SQL', 2);                 -- QL

SELECT SUBSTRING('SQL', 2, 1);          -- Q (position 2, take 1 char)

SELECT CONCAT('SQL', '-', 'Functions'); -- SQL-Functions

SELECT 'SQL' || '-' || 'Functions';     -- SQL-Functions (|| = shorthand)

SELECT TRIM(' SQL ');                   -- SQL (spaces stripped)

SELECT REPLACE('SQL', 'Q', '_');        -- S_L

-- Regex: keep only what comes AFTER @ in an email
SELECT REGEXP_REPLACE('data.nerd@gmail.com', '^.*(@)', '\1'); -- gmail.com

-- ---------------------------------------------------------------------------
-- 2. TEXT FUNCTIONS + CASE — real cleanup on messy job titles
--    1) TRIM removes stray spaces, LOWER removes case differences
--    2) LIKE '%word%' finds the word ANYWHERE in the title
--    3) CASE turns the cleaned text into standard categories
--    Order matters: check 'analyst' before 'engineer' etc.
-- ---------------------------------------------------------------------------

-- Final Example - Cleanup this using Text Functions
WITH title_lower AS (
    SELECT
        job_title,
        LOWER(TRIM(job_title)) AS job_title_clean
    FROM    job_postings_fact
)

SELECT
  job_title,
  CASE
    WHEN job_title_clean LIKE '%data%' 
     AND job_title_clean LIKE '%analyst%' THEN 'Data Analyst'
    WHEN job_title_clean LIKE '%data%' 
     AND job_title_clean LIKE '%scientist%' THEN 'Data Scientist'
    WHEN job_title_clean LIKE '%data%' 
     AND job_title_clean LIKE '%engineer%' THEN 'Data Engineer'
    ELSE 'Other'
  END AS job_title_category
FROM title_lower
ORDER BY RANDOM()
LIMIT 30;

-- ---------------------------------------------------------------------------
-- 3. IS NULL / IS NOT NULL — the ONLY correct way to test for NULL
-- ---------------------------------------------------------------------------

-- Postings that have NO salary information at all
SELECT
    job_id,
    job_title_short,
    salary_year_avg,
    salary_hour_avg
FROM job_postings_fact
WHERE salary_year_avg IS NULL
  AND salary_hour_avg IS NULL
LIMIT 10;

-- NULL does not equal anything, not even itself:
SELECT
    NULL = NULL   AS null_equals_null,   -- NULL (unknown), never TRUE
    NULL IS NULL  AS null_is_null_check, -- TRUE  (this is the correct test)
    5 + NULL      AS null_stains_math;   -- NULL (rule 2: it spreads)

-- ---------------------------------------------------------------------------
-- 4. NULLIF — convert "fake" values into real NULLs
--    NULLIF(5 + 5, 20): 10 and 20 are not equal, so it returns 10
-- ---------------------------------------------------------------------------

SELECT NULLIF(5 + 5, 20);

-- Salaries of 0 are really "missing" — NULLIF(0) converts them to NULL
-- so MEDIAN no longer gets dragged down by fake zeros.
-- Remember rule 3: aggregates ignore NULLs.
SELECT
	MEDIAN(NULLIF(salary_year_avg, 0)),
	MEDIAN(NULLIF(salary_hour_avg, 0))
FROM 
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL OR salary_year_avg IS NOT NULL
LIMIT 10;

-- Before/after: see how many 0-salaries exist and why they mislead averages
SELECT
    COUNT(*)                                        AS all_rows,
    COUNT(salary_year_avg)                          AS with_yearly,
    COUNT(*) FILTER (WHERE salary_year_avg = 0)     AS fake_zero_yearly
FROM job_postings_fact;

-- ---------------------------------------------------------------------------
-- 5. COALESCE — the fallback chain: first non-NULL value wins
-- ---------------------------------------------------------------------------

-- 5 + 5 = 10 is not NULL... wait: the first NON-NULL argument is 2? No —
-- arguments are checked left to right: NULL, NULL, 2 -> returns 2
SELECT COALESCE(NULL, NULL, 2);

-- Standardize salary: prefer the yearly figure;
-- if it is missing, convert the hourly rate to a yearly equivalent
-- (hourly * 2080 = 40 hrs/week * 52 weeks)
SELECT
	salary_year_avg,
	salary_hour_avg, 
    COALESCE(salary_year_avg, salary_hour_avg * 2080)
FROM 
    job_postings_fact
WHERE salary_hour_avg IS NOT NULL OR salary_year_avg IS NOT NULL
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 6. FINAL EXAMPLE — NULLIF + COALESCE + CASE working together
--    1) COALESCE builds one standardized salary column
--    2) CASE buckets it; notice the IS NULL check first
--       (rule 2: comparing NULL with < would silently fail)
-- ---------------------------------------------------------------------------

-- Final Example - Simplify with Coalesce
SELECT
  job_title_short,
  salary_year_avg,
  salary_hour_avg,
  COALESCE(salary_year_avg, salary_hour_avg * 2080) AS standardized_salary,
  CASE
    WHEN COALESCE(salary_year_avg, salary_hour_avg * 2080) IS NULL THEN 'Missing'
    WHEN COALESCE(salary_year_avg, salary_hour_avg * 2080) < 75000 THEN 'Low'
    WHEN COALESCE(salary_year_avg, salary_hour_avg * 2080) < 150000 THEN 'Mid'
    ELSE 'High'
  END AS salary_bucket
FROM job_postings_fact
ORDER BY standardized_salary DESC;
