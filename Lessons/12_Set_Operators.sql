/*
================================================================================
SET OPERATORS — NOTES FOR BEGINNERS
================================================================================

WHAT ARE THEY?

Set operators stack the results of TWO queries on top of each other,
like putting one table under another. Think of each query's result as
a "set of rows" and the operator as a way to combine those sets.

    JOIN  = combines tables SIDEWAYS (adds columns, matches row by row)
    SET   = combines tables VERTICALLY (stacks rows on top of each other)

THE THREE RULES (both queries must obey):

  1) SAME number of columns
  2) Column types must be compatible, position by position
     (column 1 of query A must match column 1 of query B, etc.)
  3) Output column NAMES come from the FIRST query only

  And one about ordering: ORDER BY goes only at the very END —
  it sorts the combined result, not the individual queries.

THE OPERATORS AT A GLANCE

  Imagine set A = [1, 2, 3] and set B = [3, 4]  (3 is the overlap):

  UNION        -> 1, 2, 3, 4        everything, duplicates removed
  UNION ALL    -> 1, 2, 3, 3, 4     everything, duplicates kept
  EXCEPT       -> 1, 2              in A but NOT in B (A minus B)
  EXCEPT ALL   -> 1, 2              same, but subtracts duplicates
                                     ONE-FOR-ONE (multiset math)
  INTERSECT    -> 3                 only rows that exist in BOTH
  INTERSECT ALL-> 3                 same, but keeps duplicate counts

  Without ALL  = duplicates removed (a DISTINCT is applied)
  With ALL     = duplicates kept (faster: no duplicate scan needed)

  Why care about the ALL versions?
  - UNION ALL is the fast one — use it when you KNOW rows cannot
    overlap (e.g. jobs from 2023 can never equal jobs from 2024)
  - EXCEPT ALL / INTERSECT ALL count duplicates like a multiset:
    A = [1,1,2], B = [1]  ->  A EXCEPT ALL B = [1, 2]
    (one of the two 1s matched the 1 in B and was removed; the
     leftover duplicate survives)

  ORDER MATTERS:
  - A EXCEPT B is NOT the same as B EXCEPT A (subtraction!)
  - UNION and INTERSECT are symmetric, so order does not matter

DUCKDB BONUS — * EXCLUDE (col1, col2):
Selects every column EXCEPT the listed ones. Handy here because
job_id and job_posted_date would make every posting unique, which
would hide any real duplicates when comparing the two years.
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. WARM-UP — EXCEPT ALL in one line
--    A = [1, 1, 1, 2],  B = [1, 1, 3]
--    Remove two 1s one-for-one: [1, 1, 1, 2] - [1, 1] = [1, 2]
-- ---------------------------------------------------------------------------

SELECT UNNEST([1, 1, 1, 2])
EXCEPT ALL
SELECT UNNEST([1, 1, 3]);

-- ---------------------------------------------------------------------------
-- 2. SETUP — two temp tables, one per year of postings
--    (job_id and job_posted_date are excluded on purpose:
--     they would make every row unique and hide duplicates)
-- ---------------------------------------------------------------------------

CREATE TEMP TABLE jobs_2023 AS
SELECT * EXCLUDE (job_id, job_posted_date)
FROM job_postings_fact
WHERE EXTRACT(YEAR FROM job_posted_date) = 2023;

SELECT * FROM jobs_2023;

CREATE TEMP TABLE jobs_2024 AS
SELECT * EXCLUDE (job_id, job_posted_date)
FROM job_postings_fact
WHERE EXTRACT(YEAR FROM job_posted_date) = 2024;

SELECT * FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 3. UNION — distinct rows from both sides
-- ---------------------------------------------------------------------------

-- Which unique job postings appeared in either 2023 or 2024?
-- (rows that exist in both years appear only ONCE)
SELECT * FROM jobs_2023
UNION
SELECT * FROM jobs_2024;

-- UNION also works on small summary queries — the two queries
-- just need matching columns. Names come from the first query:
SELECT 
    'jobs_2023' AS table_name,
    COUNT(*)    AS record_count
FROM jobs_2023
UNION
SELECT 
    'jobs_2024' AS table_name,
    COUNT(*) 
FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 4. UNION ALL — stack everything, keep duplicates
--    Use when the two sides CANNOT overlap (2023 vs 2024 rows are
--    never identical) -> faster because no de-duplication pass
-- ---------------------------------------------------------------------------

-- Which job postings appeared across both years, counting duplicates?
SELECT * FROM jobs_2023
UNION ALL
SELECT * FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 5. EXCEPT — keep rows of the FIRST query that have no match
--    in the second (order matters: A EXCEPT B ≠ B EXCEPT A)
-- ---------------------------------------------------------------------------

-- Which job postings appeared in 2023 but not in 2024?
-- (a job re-posted in 2024 with identical fields is dropped here)
SELECT * FROM jobs_2023
EXCEPT
SELECT * FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 6. EXCEPT ALL — same subtraction, but duplicates are removed
--    ONE-FOR-ONE: if a posting ran twice in 2023 and once in 2024,
--    one copy survives in the result (useful for "what stopped
--    being duplicated?")
-- ---------------------------------------------------------------------------

-- Which job postings from 2023 remain after subtracting matching
-- 2024 postings, one-for-one?
SELECT * FROM jobs_2023
EXCEPT ALL
SELECT * FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 7. INTERSECT — only rows present in BOTH sides
-- ---------------------------------------------------------------------------

-- Which job postings appeared in both 2023 and 2024?
-- (identical posting text both years = the job ran unchanged)
SELECT * FROM jobs_2023
INTERSECT
SELECT * FROM jobs_2024;

-- ---------------------------------------------------------------------------
-- 8. INTERSECT ALL — same, but keeps duplicate counts
--    a posting that ran 3x in 2023 and 2x in 2024 appears 2x
-- ---------------------------------------------------------------------------

-- Which job postings appeared in both years, preserving duplicate counts?
SELECT * FROM jobs_2023
INTERSECT ALL
SELECT * FROM jobs_2024;
