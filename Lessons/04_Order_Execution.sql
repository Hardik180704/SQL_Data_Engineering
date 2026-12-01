/*
================================================================================
ORDER OF EXECUTION — WRITTEN vs EXECUTED

You WRITE a query top-down starting with SELECT, but the engine EVALUATES
it bottom-up in this fixed logical order:

    ┌─────────────────────┐
    │  1. FROM            │  gather source rows; fan out with JOIN
    │      │              │
    │      ▼              │
    │  2. ON              │  join condition: keep the matching row pairs
    │      │              │
    │      ▼              │
    │  3. WHERE           │  filter individual ROWS
    │      │              │  (aggregates NOT available yet)
    │      ▼              │
    │  4. GROUP BY        │  collapse rows into groups
    │      │              │
    │      ▼              │
    │  5. HAVING          │  filter GROUPS (aggregates now available)
    │      │              │
    │      ▼              │
    │  6. SELECT          │  compute output columns & aliases
    │      │              │  (window functions evaluated here, after GROUP BY)
    │      ▼              │
    │  7. DISTINCT        │  remove duplicate output rows
    │      │              │
    │      ▼              │
    │  8. ORDER BY        │  sort (SELECT aliases usable from here on)
    │      │              │
    │      ▼              │
    │  9. LIMIT / OFFSET  │  keep only the first N rows
    └─────────────────────┘

Written order:   SELECT → FROM → JOIN → WHERE → GROUP BY → HAVING → ORDER BY → LIMIT
Executed order:  FROM → JOIN → WHERE → GROUP BY → HAVING → SELECT → DISTINCT → ORDER BY → LIMIT

KEY IMPLICATIONS
- WHERE runs BEFORE GROUP BY/HAVING, so aggregate filters belong in HAVING
- SELECT aliases are computed at step 6 — standard SQL cannot use them in
  WHERE/GROUP BY/HAVING (steps 3-5), only in ORDER BY (step 8)
- DuckDB is lenient and DOES allow aliases in WHERE/GROUP BY/HAVING
  ("lateral column alias" support), but relying on it hurts portability
- Because WHERE runs before the join is finalized, filtering the LEFT table
  in WHERE of a LEFT JOIN can silently turn it into an INNER JOIN — filter
  the left side in ON or a subquery/CTE instead
================================================================================
*/

-- ---------------------------------------------------------------------------
-- Example 1 — the classic execution-order query
/*
Find the top 10 companies for posting jobs
They must have >3000 postings
Limit this to only US jobs
*/
-- Walkthrough of how the engine runs it:
--   1. FROM  job_postings_fact                (load fact rows)
--   2. ON/JOIN company_dim                    (attach company names)
--   3. WHERE jpf.job_country = 'United States' (drop non-US rows)
--   4. GROUP BY cd.name                       (one group per company)
--   5. HAVING COUNT > 3000                    (drop small companies)
--   6. SELECT aliases                         (build output columns)
--   7. ORDER BY posting_count DESC            (sort using the alias)
--   8. LIMIT 10                               (final output)
-- ---------------------------------------------------------------------------

SELECT
    cd.name AS company_name,
    COUNT(jpf.job_id) AS posting_count
FROM job_postings_fact AS jpf 
LEFT JOIN company_dim AS cd 
    ON jpf.company_id = cd.company_id
WHERE jpf.job_country = 'United States'
GROUP BY cd.name
HAVING COUNT(jpf.job_id) > 3000
ORDER BY posting_count DESC
LIMIT 10;

-- ---------------------------------------------------------------------------
-- Example 2 — WHERE vs HAVING (row filter vs group filter)
--    WHERE  > 3000 rows?       -> invalid: COUNT doesn't exist until after GROUP BY
--    HAVING > 3000 groups?     -> correct place for aggregate conditions
-- ---------------------------------------------------------------------------

SELECT
    jpf.job_title_short AS title,
    COUNT(*) AS job_count
FROM job_postings_fact AS jpf
WHERE jpf.salary_year_avg IS NOT NULL     -- row-level: runs BEFORE grouping
GROUP BY title                            -- alias OK in DuckDB; standard SQL wants the column
HAVING COUNT(*) > 3000                    -- group-level: aggregate condition
ORDER BY job_count DESC;

-- ---------------------------------------------------------------------------
-- Example 3 — the LEFT JOIN + WHERE trap
--    Putting a LEFT-table filter in WHERE after a LEFT JOIN turns it
--    into an INNER JOIN (unmatched rows are already NULL and get filtered).
--    Correct place: the ON clause.
-- ---------------------------------------------------------------------------

-- WRONG (silently drops postings with no company):
-- SELECT ...
-- FROM job_postings_fact AS jpf
-- LEFT JOIN company_dim AS cd ON jpf.company_id = cd.company_id
-- WHERE jpf.job_country = 'United States'
--   AND jpf.salary_year_avg IS NOT NULL

-- RIGHT (LEFT JOIN still preserves unmatched left rows):
SELECT
    jpf.job_title_short,
    cd.name AS company_name,
    jpf.salary_year_avg
FROM job_postings_fact AS jpf
LEFT JOIN company_dim AS cd
    ON  jpf.company_id = cd.company_id
    AND jpf.salary_year_avg IS NOT NULL    -- filter left side here
LIMIT 10;
