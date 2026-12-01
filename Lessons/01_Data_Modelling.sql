/*
================================================================================
DATA MODELLING — THEORY NOTES
================================================================================

1) OLTP vs OLAP — the two kinds of database workloads

   OLTP (Online Transaction Processing)
   - Purpose: RUN the business (orders, payments, signups, inventory)
   - Many short, concurrent read/write transactions
   - Row-oriented storage; highly normalized (3NF) to avoid write anomalies
   - Optimized for INSERT / UPDATE / DELETE of single records
   - Example: a payments app's PostgreSQL database

   OLAP (Online Analytical Processing)
   - Purpose: ANALYZE the business (dashboards, trends, KPIs)
   - Fewer, heavier, read-mostly queries that scan millions of rows
   - Column-oriented storage; denormalized to minimize joins
   - Optimized for aggregations (SUM, COUNT, AVG over many rows)
   - Example: this DuckDB 'data_jobs' warehouse

   TYPICAL OPERATIONS on each side:

   OLTP operations (record-level, must be fast and safe)
   - SELECT one record by key        "find order #1234"
   - INSERT a new record             "create this user"
   - UPDATE / DELETE one record      "change this address"
   - TRANSACTIONS: several changes grouped as ALL-or-NOTHING
     (ACID: atomic, consistent, isolated, durable)
     "move money A->B = debit A AND credit B, both or neither"

   OLAP operations (set-level, scan everything)
   - AGGREGATE                       "median salary per job title"
   - GROUP BY + filter               "postings per month in 2024"
   - JOIN fact + dimensions          "salary by company by skill"
   - WINDOW calculations             "running totals, rankings"
   - ROLL UP   : detail -> summary   (day -> month -> year)
   - DRILL DOWN: summary -> detail   (year -> month -> day)
   - SLICE/DICE: cut the cube by one / several dimensions
                 (only 2024, only Data Engineers, only US)
   - PIVOT: rows become columns       (months across the top)

   Rule of thumb: OLTP answers "what happened to THIS record?",
   OLAP answers "what are the trends across ALL records?"
   That difference drives the modelling: OLTP normalizes for fast
   writes, OLAP denormalizes (star schema) for fast reads.

2) Types of schemas in a Data Warehouse

   a) STAR SCHEMA  (most common)
      - One central FACT table (transactions/events) directly joined
        to several DENORMALIZED dimension tables by keys
      - Few joins, easy to understand, fast for BI queries
      - This dataset: job_postings_fact (fact) + company_dim,
        skills_dim (dimensions), skills_job_dim (bridge table)

   b) SNOWFLAKE SCHEMA
      - Like a star schema, but dimensions are NORMALIZED into
        sub-dimensions (e.g., company_dim -> location_dim -> region_dim)
      - Saves storage, enforces consistency, but requires MORE joins
        and is slower for analytical queries

   c) GALAXY SCHEMA (fact constellation)
      - Multiple fact tables SHARE dimension tables
      - Used in large warehouses (e.g., job postings fact + user
        activity fact both sharing a date_dim and company_dim)

   Key terminology:
   - FACT table   = measurable events (job postings, sales, clicks)
   - DIMENSION    = descriptive context (who, what, where: company, skill)
   - BRIDGE table = resolves many-to-many relationships (skills_job_dim)

3) ETL vs ELT — how data gets into the warehouse

   ETL: Extract -> Transform -> Load
   - Transform the data BEFORE loading it into the warehouse
   - Traditional approach: on-prem databases with limited compute,
     strict target schemas
   - Tools: Informatica, SSIS, Talend
   - Downside: raw data is lost, changes require re-extracting

   ELT: Extract -> Load -> Transform
   - Load RAW data first, transform INSIDE the warehouse using SQL
   - Modern approach: cloud warehouses scale compute cheaply
     (Snowflake, BigQuery, Databricks, DuckDB)
   - Raw data preserved -> reprocessable, auditable
   - Transforms are just SQL -> versioned in git (like these lessons),
     orchestrated with tools like dbt
   - Flexible schema (schema-on-read) for semi-structured data

================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. EXPLORE THE DATA MODEL — what tables exist and how they relate
-- ---------------------------------------------------------------------------

PRAGMA show_tables_expanded;

DESCRIBE job_postings_fact;

-- Full column listing across every table in the 'data_jobs' database
SELECT
    table_name,
    column_name,
    data_type
FROM
    information_schema.columns
WHERE table_catalog = 'data_jobs'
ORDER BY
    table_name,
    ordinal_position;

/*
Entity-Relationship sketch of this STAR SCHEMA:

    company_dim ──(company_id)──> job_postings_fact <──(job_id)── skills_job_dim <──(skill_id)── skills_dim
      (dim)                          (fact)                           (bridge)                    (dim)

    - job_postings_fact : 1 row per job posting  (the measurable event)
    - company_dim       : 1 row per company      (who posted it)
    - skills_job_dim    : 1 row per job+skill    (bridge for many-to-many)
    - skills_dim        : 1 row per skill        (what skill it is)
*/

-- Sample of the fact table
SELECT
    job_id,
    job_title_short,
    salary_year_avg,
    company_id
FROM
    job_postings_fact
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. GRAIN — one row = one job posting. Verify the fact table's grain.
-- ---------------------------------------------------------------------------

SELECT
    COUNT(*)                AS total_rows,
    COUNT(DISTINCT job_id)  AS distinct_jobs
FROM
    job_postings_fact;

-- ---------------------------------------------------------------------------
-- 3. CARDINALITY — sizes of each dimension relative to the fact table
-- ---------------------------------------------------------------------------

SELECT 'job_postings_fact' AS table_name, COUNT(*) AS row_count FROM job_postings_fact
UNION ALL
SELECT 'company_dim',      COUNT(*) FROM company_dim
UNION ALL
SELECT 'skills_dim',       COUNT(*) FROM skills_dim
UNION ALL
SELECT 'skills_job_dim',   COUNT(*) FROM skills_job_dim;

-- Average number of skills attached to each job posting (fact -> bridge)
SELECT
    COUNT(*) / COUNT(DISTINCT job_id) AS avg_skills_per_job
FROM
    skills_job_dim;

-- ---------------------------------------------------------------------------
-- 4. REFERENTIAL INTEGRITY — do all fact keys resolve to their dimensions?
-- ---------------------------------------------------------------------------

-- Postings whose company_id has no match in company_dim (orphans)
SELECT COUNT(*) AS orphan_postings
FROM job_postings_fact AS jpf
ANTI JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id;

-- Postings that DO resolve to a company (sanity check: orphans + matched = total)
SELECT COUNT(*) AS matched_postings
FROM job_postings_fact AS jpf
INNER JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id;

-- ---------------------------------------------------------------------------
-- 5. RELATIONSHIPS IN ACTION — fact joined to its dimensions
-- ---------------------------------------------------------------------------

-- Each posting -> its company (many-to-one: N postings, 1 company)
SELECT
    cd.name                AS company_name,
    COUNT(jpf.job_id)      AS postings
FROM job_postings_fact AS jpf
INNER JOIN company_dim AS cd
    ON jpf.company_id = cd.company_id
GROUP BY cd.name
ORDER BY postings DESC
LIMIT 10;

-- Each posting -> its skills (one-to-many through the bridge table)
SELECT
    jpf.job_id,
    jpf.job_title_short,
    sd.skills
FROM job_postings_fact AS jpf
INNER JOIN skills_job_dim AS sjd
    ON jpf.job_id = sjd.job_id
INNER JOIN skills_dim AS sd
    ON sjd.skill_id = sd.skill_id
LIMIT 10;
