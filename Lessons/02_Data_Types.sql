/*
================================================================================
DATA TYPES — THEORY NOTES
================================================================================

Why data types matter:
- Storage: columnar databases compress each type differently (integers and
  low-cardinality strings compress far better than raw text)
- Correctness: '2023-01-15' as VARCHAR cannot be compared or grouped as a date
- Performance: joins and filters on native types avoid runtime casting
- Semantics: DECIMAL for money (exact), FLOAT/DOUBLE for measurements (approx)

Common type families:

  NUMERIC
    - INTEGER, BIGINT      -> whole numbers (IDs, counts)
    - DECIMAL / NUMERIC    -> exact decimals (money, rates)
    - FLOAT / DOUBLE       -> approximate scientific decimals
  TEXT
    - VARCHAR, CHAR, TEXT  -> strings (VARCHAR is standard in DuckDB)
  DATE & TIME
    - DATE, TIME           -> calendar date, time of day
    - TIMESTAMP            -> date + time (job_posted_date)
    - INTERVAL             -> a span of time (e.g. INTERVAL '30 days')
  BOOLEAN
    - TRUE / FALSE / NULL  (job_work_from_home)
  SEMI-STRUCTURED
    - JSON, arrays [], structs {}, maps (covered in 11_Nested_Functions)
  SPECIAL
    - UUID, BLOB, ENUM

Implicit vs explicit casting:
- IMPLICIT: the engine converts automatically (e.g., INTEGER -> BIGINT in a join)
- EXPLICIT: you convert with CAST(x AS type) or the ::type shorthand
- Bad implicit casts cause silent data issues -> prefer explicit casts
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. INSPECT TYPES — what types does each table actually use?
-- ---------------------------------------------------------------------------

SELECT
    table_name,
    column_name,
    data_type
FROM
    information_schema.columns
WHERE table_name = 'job_postings_fact';

-- Type distribution across the whole data_jobs database
SELECT
    data_type,
    COUNT(*) AS column_count
FROM
    information_schema.columns
WHERE table_catalog = 'data_jobs'
GROUP BY
    data_type
ORDER BY
    column_count DESC;

-- ---------------------------------------------------------------------------
-- 2. typeof() — the type of any value or expression
-- ---------------------------------------------------------------------------

SELECT
    typeof(1)                        AS int_type,        -- INTEGER
    typeof(1.5)                      AS decimal_type,    -- DECIMAL (exact)
    typeof('sql')                    AS text_type,       -- VARCHAR
    typeof(TRUE)                     AS bool_type,       -- BOOLEAN
    typeof(DATE '2023-01-15')        AS date_type,       -- DATE
    typeof(TIMESTAMP '2023-01-15')   AS timestamp_type;  -- TIMESTAMP

-- ---------------------------------------------------------------------------
-- 3. EXPLICIT CASTING — CAST() and the :: shorthand
-- ---------------------------------------------------------------------------

SELECT CAST('2023-10-25' AS DATE)      AS cast_syntax,
       '2023-10-25'::DATE              AS shorthand_syntax;

-- Timestamp -> DATE (drops the time part)
SELECT
    job_posted_date,
    job_posted_date::DATE AS posted_date_only
FROM
    job_postings_fact
LIMIT 5;

-- DECIMAL -> INTEGER (truncates, does NOT round)
SELECT
    job_title_short,
    salary_year_avg,
    salary_year_avg::INT AS salary_whole_dropped,          -- 123456.7 -> 123456
    ROUND(salary_year_avg)::INT AS salary_whole_rounded    -- 123456.7 -> 123457
FROM
    job_postings_fact
WHERE salary_year_avg IS NOT NULL
LIMIT 5;

-- ---------------------------------------------------------------------------
-- 4. FAILED vs SAFE CASTING — TRY_CAST returns NULL instead of erroring
-- ---------------------------------------------------------------------------

-- SELECT 'abc'::INT;                    -- ERROR: could not convert
SELECT TRY_CAST('abc' AS INT)           AS bad_cast_is_null,     -- NULL
       TRY_CAST('123' AS INT)           AS good_cast_works,      -- 123
       COALESCE(TRY_CAST('abc' AS INT), 0) AS with_fallback;     -- 0

-- Safe-cast pattern used on real salary data
SELECT
    job_title_short,
    TRY_CAST(salary_year_avg AS DECIMAL(10, 2)) AS salary_safe
FROM
    job_postings_fact
LIMIT 5;

-- ---------------------------------------------------------------------------
-- 5. TYPES IN PRACTICE — deriving new typed columns from existing ones
-- ---------------------------------------------------------------------------

SELECT
    job_posted_date,
    EXTRACT(YEAR FROM job_posted_date)::INT      AS posted_year,
    EXTRACT(MONTH FROM job_posted_date)::INT     AS posted_month,
    job_posted_date::DATE + INTERVAL '30 days'   AS month_later_date,
    (job_work_from_home)                         AS is_remote
FROM
    job_postings_fact
LIMIT 5;
