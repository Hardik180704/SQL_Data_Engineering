/*
================================================================================
JOINS — every join type combines rows from 2+ tables using a condition.

The number of output rows depends on what each type KEEPS:

  INNER JOIN        only rows with a match in BOTH tables
  LEFT JOIN         all rows from the left table + matches (NULLs if none)
  RIGHT JOIN        all rows from the right table + matches (NULLs if none)
  FULL OUTER JOIN   all rows from BOTH sides (NULLs where no match)
  SELF JOIN         a table joined to itself (needs aliases)

Rules of thumb:
- Fact -> dimension navigation: LEFT JOIN from the fact table
- Finding unmatched rows: LEFT JOIN ... WHERE right.key IS NULL
- Never join on nullable/unreliable keys without checking for duplicates
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. INNER JOIN — only postings whose company_id exists in company_dim
-- ---------------------------------------------------------------------------

SELECT
    jpf.job_id,
    jpf.job_title_short,
    cd.name AS company_name,
    jpf.job_location
FROM
    job_postings_fact AS jpf
INNER JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. LEFT JOIN — keeps ALL postings, even ones with an unknown company
--    (the workhorse for navigating fact -> dimension)
-- ---------------------------------------------------------------------------

EXPLAIN ANALYZE
SELECT
    jpf.job_id,
    jpf.job_title_short,
    cd.company_id,
    cd.name AS company_name,
    jpf.job_location
FROM
    job_postings_fact AS jpf
LEFT JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 3. RIGHT JOIN — keeps ALL companies, even ones with no postings
--    (same as swapping the tables in a LEFT JOIN; rarely written this way)
-- ---------------------------------------------------------------------------

SELECT
    cd.name AS company_name,
    jpf.job_id,
    jpf.job_title_short
FROM
    job_postings_fact AS jpf
RIGHT JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 4. FULL OUTER JOIN — keeps unmatched rows from BOTH sides
--    classic use: data quality checks (find orphans either way)
-- ---------------------------------------------------------------------------

SELECT
    jpf.job_id,
    jpf.job_title_short,
    cd.name AS company_name
FROM
    job_postings_fact AS jpf
FULL OUTER JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id
WHERE jpf.job_id IS NULL          -- company exists, posting orphaned
   OR cd.company_id IS NULL       -- posting exists, company missing
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 5. SELF JOIN — join a table to itself using two aliases
--    here: pairs of different job titles posted by the same company
-- ---------------------------------------------------------------------------

SELECT
    j1.company_id,
    j1.job_title_short AS title_a,
    j2.job_title_short AS title_b
FROM job_postings_fact AS j1
INNER JOIN job_postings_fact AS j2
    ON  j1.company_id = j2.company_id
    AND j1.job_id < j2.job_id          -- prevents (A,B) & (B,A) duplicates
WHERE j1.job_title_short <> j2.job_title_short
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 6. NON-EQUI (INEQUALITY) JOIN — ON can use any comparison, not just =
--    here: bucket salaries into bands via a range join
-- ---------------------------------------------------------------------------

WITH salary_bands AS (
    SELECT * FROM (VALUES
        ('Low',  0,      75000),
        ('Mid',  75000,  150000),
        ('High', 150000, 999999)
    ) AS t(band, min_salary, max_salary)
)
SELECT
    sb.band,
    COUNT(*) AS jobs_in_band
FROM job_postings_fact AS jpf
INNER JOIN salary_bands AS sb
    ON jpf.salary_year_avg >= sb.min_salary
   AND jpf.salary_year_avg <  sb.max_salary
GROUP BY sb.band
ORDER BY jobs_in_band DESC;

-- ---------------------------------------------------------------------------
-- 7. MULTIPLE JOINS — the classic fact + bridge + dimension chain
--    (skills_job_dim is a bridge table: 1 job -> many skills)
-- ---------------------------------------------------------------------------

SELECT
    sd.skills,
    COUNT(*)                          AS skill_demand_count,
    MEDIAN(jpf.salary_year_avg)::INT  AS median_salary
FROM job_postings_fact AS jpf
INNER JOIN skills_job_dim AS sjd
    ON jpf.job_id = sjd.job_id
INNER JOIN skills_dim AS sd
    ON sjd.skill_id = sd.skill_id
WHERE jpf.job_title_short = 'Data Engineer'
  AND jpf.salary_year_avg IS NOT NULL
GROUP BY sd.skills
ORDER BY skill_demand_count DESC
LIMIT 10;
