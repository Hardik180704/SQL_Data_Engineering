/*
================================================================================
NESTED FUNCTIONS & SEMI-STRUCTURED TYPES — NOTES FOR BEGINNERS
================================================================================

WHAT IS A NESTED FUNCTION?

A function call INSIDE another function call. The inner call runs
FIRST and its output becomes the input of the outer call — read
them inside-out:

    UPPER(TRIM('  sql  '))   ->   TRIM runs first  ->  UPPER('sql')  -> 'SQL'

Chaining small functions is how real data cleaning is done:
trim, lowercase, extract, then format.

WHY THIS LESSON IS ABOUT ARRAYS/STRUCTS/MAPS/JSON

Relational tables are strict: one value per cell. But real data
(the skills of a job, an API response, an event log) often comes
as a BLOB of nested values. DuckDB can store those INSIDE a column
as semi-structured types:

  ARRAY    an ordered list of values of the SAME type
           ['python', 'sql', 'r']         -> reach items by position: skills[1]

  STRUCT   a group of NAMED fields, like a mini row inside a cell
           {skill: 'python', type: 'programming'}
           -> reach fields by name: s.skill  (order and names matter)

  MAP      key -> value pairs, like a dictionary
           MAP{'skill': 'python'}
           -> reach values by key: skill_type['skill']

  JSON     text written in a standard nested format; DuckDB can parse
           it and extract fields (json_extract_string)

THE TWO BRIDGE FUNCTIONS (rows <-> lists):

  ARRAY_AGG(col)  many ROWS  -> ONE list in a cell   (build a list)
  UNNEST(list)    ONE list   -> many ROWS            (explode a list)

  ARRAY_AGG and UNNEST are opposites. The final examples use both:
  aggregate each job's skills into a list (for co-workers), then
  UNNEST them back to rows when it's time to run statistics.

WHY CARE?
  - Store one job's many skills in one row (easy hand-off to others)
  - Ingest raw JSON exactly as it arrives (schema-on-read, see ELT
    notes in 01_Data_Modelling.sql)
  - Then flatten with UNNEST whenever you need normal rows to
    aggregate/join on

POSITION NOTES:
  - Arrays are 1-BASED in DuckDB: skills[1] is the FIRST item
  - UNNEST(list).field lets you dig straight into struct fields
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. ARRAYS — ordered lists, 1-based positions
-- ---------------------------------------------------------------------------

-- Array Intro
SELECT ['python', 'sql', 'r'] AS skills_array;

-- ARRAY_AGG turns rows into a list; then pull items out by position.
-- Inside-out: build 'skills' rows -> aggregate to ONE list -> index it
WITH skills AS (
    SELECT 'python' AS skill
    UNION ALL 
    SELECT 'sql'
    UNION ALL
    SELECT 'r'
), skills_array AS (
    SELECT ARRAY_AGG(skill ORDER BY skill) AS skills
    FROM skills
)
SELECT 
    skills[1] AS first_skill,
    skills[2] AS second_skill,
    skills[3] AS third_skill
FROM skills_array;

-- ---------------------------------------------------------------------------
-- 2. STRUCTS — named fields inside one cell (like a mini row)
-- ---------------------------------------------------------------------------

-- STRUCT
SELECT { skill: 'python', type: 'programming' } AS skill_struct;

-- STRUCT_PACK builds the same thing; fields reached by name (s.skill)
WITH skill_struct AS(
    SELECT
        STRUCT_PACK(
            skill := 'python',
            type := 'programming'
        ) AS s
)
SELECT
    s.skill,
    s.type
FROM skill_struct;

-- Aggregate table rows -> one struct per row of the source
WITH skill_table AS (
    SELECT 'python' AS skills, 'programming' AS types
    UNION ALL 
    SELECT 'sql', 'query_language'
    UNION ALL
    SELECT 'r', 'programming'
)
SELECT
    STRUCT_PACK(
        skill := skills,
        type := types
    )
FROM skill_table;

-- ---------------------------------------------------------------------------
-- 3. ARRAY OF STRUCTS — a list where each item has named fields
--    (very common: one cell = one job's full skill profile)
-- ---------------------------------------------------------------------------

-- Array of Structs
SELECT [
    { skill: 'python', type: 'programming' },
    { skill: 'sql', type: 'query_language' }
] AS skills_array_of_structs;

WITH skill_table AS (
    SELECT 'python' AS skills, 'programming' AS types
    UNION ALL 
    SELECT 'sql', 'query_language'
    UNION ALL
    SELECT 'r', 'programming'
), skills_array_struct AS (
    SELECT
        ARRAY_AGG(
            STRUCT_PACK(
                skill := skills,
                type := types
            )
        ) array_struct
    FROM skill_table
)
SELECT
    array_struct[1].skill,
    array_struct[2].type,
    array_struct[3]
FROM skills_array_struct;

-- ---------------------------------------------------------------------------
-- 4. MAPS — values reached by KEY (no fixed order, lookup by name)
-- ---------------------------------------------------------------------------

-- MAP
WITH skill_map AS (
    SELECT MAP {'skill' : 'python', 'type': 'programming'} AS skill_type
)
SELECT
    skill_type['skill'],
    skill_type['type']
FROM
    skill_map;

-- ---------------------------------------------------------------------------
-- 5. JSON — nested data as TEXT; parse and pull fields out.
--    '::JSON' parses, json_extract_string walks the path '$.skill'
-- ---------------------------------------------------------------------------

-- JSON
WITH raw_skill_json AS (
    SELECT
        '{"skill":"python", "type":"programming"}'::JSON AS skill_json
)
SELECT
    STRUCT_PACK(
        skill := json_extract_string(skill_json, '$.skill'),
        type := json_extract_string(skill_json, '$.type')
    )
FROM raw_skill_json;

-- JSON to Array of Structs — parse a JSON array, explode it with
-- json_each, then rebuild it as a typed DuckDB array of structs
-- (the classic "ingest raw JSON, store it typed" pattern)
WITH raw_json AS (
  SELECT
    '[
      {"skill":"python","type":"programming"},
      {"skill":"sql","type":"query_language"},
      {"skill":"r","type":"programming"}
    ]'::JSON AS skills_json
)
SELECT
  ARRAY_AGG(
    STRUCT_PACK(
      skill := json_extract_string(e.value, '$.skill'),
      type  := json_extract_string(e.value, '$.type')
    )
    ORDER BY json_extract_string(e.value, '$.skill')
  ) AS skills
FROM raw_json, json_each(skills_json) AS e;

-- ---------------------------------------------------------------------------
-- 6. FINAL EXAMPLE A — ARRAY_AGG on real data:
--    many skills rows per job -> ONE list per job (hand-off table).
--    Inside-out: join fact -> bridge -> dim, then collect per job
-- ---------------------------------------------------------------------------

-- Arrays - Final Example
-- Build a flat skill table for co-workers to access job titles, salary info, and skills in one table

CREATE OR REPLACE TEMP TABLE job_skills_array AS
SELECT
    jpf.job_id,
    jpf.job_title_short,
    jpf.salary_year_avg,
    ARRAY_AGG(sd.skills) AS skills_array
FROM job_postings_fact AS jpf
LEFT JOIN skills_job_dim AS sjd
    ON jpf.job_id = sjd.job_id
LEFT JOIN skills_dim AS sd
    ON sd.skill_id = sjd.skill_id
GROUP BY ALL;

-- UNNEST explodes the lists back to rows -> now you can run
-- normal GROUP BY statistics (median salary per skill)
-- From the perspective of a Data Analyst, analyze the median salary per skill

WITH flat_skills AS (
    SELECT
        job_id,
        job_title_short,
        salary_year_avg,
        UNNEST(skills_array) AS skill
    FROM
        job_skills_array
)
SELECT
    skill,
    MEDIAN(salary_year_avg) AS median_salary
FROM flat_skills
GROUP BY skill;

-- ---------------------------------------------------------------------------
-- 7. FINAL EXAMPLE B — same pattern, but each list item is a STRUCT
--    (skill + type together); UNNEST(...).field digs into the struct
-- ---------------------------------------------------------------------------

-- Array of Structs - Final Example
-- Build a flat skill & type table for co-workers to access job titles, salary info, skills, and type in one table

CREATE OR REPLACE TEMP TABLE job_skills_array_struct AS
SELECT
    jpf.job_id,
    jpf.job_title_short,
    jpf.salary_year_avg,
    ARRAY_AGG(
        STRUCT_PACK(
            skill_type := sd.type,
            skill_name := sd.skills
        )
    ) AS skills_type
FROM job_postings_fact AS jpf
LEFT JOIN skills_job_dim AS sjd
    ON jpf.job_id = sjd.job_id
LEFT JOIN skills_dim AS sd
    ON sd.skill_id = sjd.skill_id
GROUP BY ALL;

-- From the perspective of a Data Analyst, analyze the median salary per type of skill

WITH flat_skills AS (
    SELECT
        job_id,
        job_title_short,
        salary_year_avg,
        UNNEST(skills_type).skill_type AS skill_type,
        UNNEST(skills_type).skill_name AS skill_name
    FROM
        job_skills_array_struct
)
SELECT
    skill_type,
    MEDIAN(salary_year_avg) AS median_salary
FROM flat_skills
GROUP BY skill_type;
