/*
================================================================================
DDL & DML PART 2 — NOTES FOR BEGINNERS
================================================================================

THIS LESSON: building tables and views FROM QUERIES instead of
defining empty columns by hand.

1) CTAS — "CREATE TABLE AS SELECT"

    CREATE OR REPLACE TABLE t AS <any SELECT query>

  The table's columns and types are INFERRED from the query result.
  The query runs once; the rows are SAVED to disk (a snapshot).

  - OR REPLACE  : if the table exists, drop it and rebuild —
                  perfect for re-runnable pipelines ("run me daily")
  - Without it, CREATE fails when the table already exists

  Classic use — FLATTENING (denormalization):
  Here we join the fact table to company_dim once and store the
  result as one wide table (job_postings_flat). Analysts then query
  ONE table instead of re-running the join every time.
  (This is exactly the OLAP idea from 01_Data_Modelling.sql:
   pay once at load time, read fast afterwards.)

  TABLE vs VIEW — the key difference:

    TABLE (via CTAS) : data is STORED. Fast to read, but it does
                       NOT update when sources change (a snapshot)
    VIEW             : only the QUERY is saved. No data stored —
                       it runs fresh against the underlying tables
                       every time you select from it (always current,
                       but pays the query cost each time)

  Rule of thumb: expensive + rarely-changing -> TABLE;
  cheap + always-should-be-current -> VIEW

2) VIEWS as a filter layer

  The view below joins the flat table with priority_roles and keeps
  only priority_lvl = 1 titles. Consumers just read the view — the
  join/filter logic lives in one place (change it once, everywhere
  updates).
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. CTAS — flatten fact + dimension into one wide, stored table
--    Columns come from the SELECT list (note the alias
--    cd.name AS company_name — aliases define the new column names)
-- ---------------------------------------------------------------------------

CREATE OR REPLACE TABLE staging.job_postings_flat AS 
SELECT
    jpf.job_id,
    jpf.job_title_short,
    jpf.job_title,
    jpf.job_location,
    jpf.job_via,
    jpf.job_schedule_type,
    jpf.job_work_from_home,
    jpf.search_location,
    jpf.job_posted_date,
    jpf.job_no_degree_mention,
    jpf.job_health_insurance,
    jpf.job_country,
    jpf.salary_rate,
    jpf.salary_year_avg,
    jpf.salary_hour_avg,
    cd.name AS company_name
FROM data_jobs.job_postings_fact AS jpf
LEFT JOIN data_jobs.company_dim AS cd
    ON jpf.company_id = cd.company_id;

-- Sanity check: did all rows make it into the snapshot?
SELECT 
    COUNT(*)
FROM
    staging.job_postings_flat;

-- ---------------------------------------------------------------------------
-- 2. VIEW — a SAVED QUERY, not saved data.
--    Every select from it re-runs the join + filter underneath,
--    so it always reflects current table contents
-- ---------------------------------------------------------------------------

CREATE OR REPLACE VIEW staging.priority_jobs_flat_view AS
SELECT 
    jpf.*
FROM
    staging.job_postings_flat AS jpf
JOIN staging.priority_roles AS r
    ON jpf.job_title_short = r.role_name
WHERE 
    r.priority_lvl = 1;

-- Query the view like a normal table — the logic runs behind the scenes
SELECT
    job_title_short, 
    COUNT(*) AS job_count
FROM
    staging.priority_jobs_flat_view
GROUP BY
    job_title_short
ORDER BY
    job_count DESC;
