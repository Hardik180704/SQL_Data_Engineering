/*
================================================================================
DDL & DML PART 1 — NOTES FOR BEGINNERS
================================================================================

TWO FAMILIES OF SQL STATEMENTS

  DDL (Data Definition Language) — build the CONTAINERS
    CREATE, ALTER, DROP
    "Define the structure: databases, schemas, tables, columns"
    Like an architect drawing the blueprint.

  DML (Data Manipulation Language) — work with the CONTENTS
    INSERT, UPDATE, DELETE, SELECT
    "Put data in, change it, read it"
    Like moving furniture into the rooms.

THE HIERARCHY (think: building -> floors -> rooms)

    DATABASE  jobs_mart        the big container
      └─ SCHEMA  staging       a folder inside, for organizing
           └─ TABLE  priority_roles   the actual rows & columns

  You qualify objects with dots: database.schema.table
  e.g. staging.priority_roles inside jobs_mart

SAFETY KEYWORDS

  IF NOT EXISTS / IF EXISTS  -> make commands repeatable ("idempotent"):
     CREATE TABLE IF NOT EXISTS  : only build it the first time
     DROP DATABASE IF EXISTS ... : no error if it's already gone
  (That's why the DROP lines are safe to keep commented — flip them
   on to tear down and rebuild from scratch.)

THE CATALOG — information_schema
  Every database keeps a list of itself (schemas, tables, columns).
  Querying information_schema = "ask the catalog what exists".
  SHOW DATABASES / DESCRIBE table are shortcut commands for the same.

WATCH OUT — UPDATE without WHERE changes EVERY row. Always write the
WHERE clause first, then fill in the SET.
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. DDL: DATABASE level — create the top-level container
-- ---------------------------------------------------------------------------

CREATE DATABASE IF NOT EXISTS jobs_mart;

SHOW DATABASES;

-- DROP DATABASE IF EXISTS jobs_mart;   -- the undo button (tears down everything)

-- Ask the catalog: which schemas (and their owners) exist?
SELECT
    *
FROM
    information_schema.schemata;

-- Move into our new database: unqualified names now resolve here
USE jobs_mart;

-- ---------------------------------------------------------------------------
-- 2. DDL: SCHEMA level — a folder to organize related tables
-- ---------------------------------------------------------------------------

CREATE SCHEMA IF NOT EXISTS staging;

-- DROP SCHEMA IF EXISTS staging;

-- ---------------------------------------------------------------------------
-- 3. DDL: TABLE level — define columns with types + a primary key
--    PRIMARY KEY = unique identity for each row (no duplicates/NULLs),
--    it is how other tables can reliably reference this one
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS staging.preferred_roles (
    role_id INT PRIMARY KEY,
    role_name VARCHAR
);

-- What tables exist now? (catalog again)
SELECT
    *
FROM
    information_schema.tables
WHERE table_catalog = 'jobs_mart';

-- DROP TABLE IF EXISTS staging.preferred_roles;

-- ---------------------------------------------------------------------------
-- 4. DML: INSERT — put rows in, column by column
-- ---------------------------------------------------------------------------

INSERT INTO staging.preferred_roles (role_id, role_name)
VALUES
    (1, 'Data Engineer'),
    (2, 'Senior Data Engineer'),
    (3, 'Lead Data Engineer'),
    (4, 'Data Engineering Manager'),
    (5, 'Data Architect'),
    (6, 'ETL Developer'),
    (7, 'Big Data Engineer'),
    (8, 'Machine Learning Engineer'),
    (9, 'Data Scientist'),
    (10, 'Business Intelligence Developer');

SELECT
    *
FROM
    staging.preferred_roles;

-- ---------------------------------------------------------------------------
-- 5. DDL: ALTER — change an EXISTING table's structure
-- ---------------------------------------------------------------------------

-- Add a new column to every existing row (they all start NULL)
ALTER TABLE staging.preferred_roles
ADD COLUMN preferred_role BOOLEAN;

-- DROP COLUMN: remove a column (and its data) entirely
-- ALTER TABLE staging.preferred_roles
-- DROP COLUMN preferred_role;

-- ---------------------------------------------------------------------------
-- 6. DML: UPDATE — fill values in existing rows.
--    The WHERE picks which rows; no WHERE = every row (danger!)
-- ---------------------------------------------------------------------------

UPDATE staging.preferred_roles
SET preferred_role = TRUE
WHERE role_name IN ('Data Engineer', 'Senior Data Engineer', 'Lead Data Engineer', 'Data Engineering Manager', 'Data Architect');

-- ---------------------------------------------------------------------------
-- 7. MORE ALTER — renaming and retyping
-- ---------------------------------------------------------------------------

-- Rename the table itself
ALTER TABLE staging.preferred_roles
RENAME TO priority_roles;

SELECT
    *
FROM
    staging.priority_roles;

-- Rename one column
ALTER TABLE staging.priority_roles
RENAME COLUMN preferred_role TO priority_lvl;

-- Change a column's data type (BOOLEAN -> INT, for ranking levels)
ALTER TABLE staging.priority_roles
ALTER COLUMN priority_lvl TYPE INT;

-- ---------------------------------------------------------------------------
-- 8. DML: UPDATE again — one specific row, by its primary key
-- ---------------------------------------------------------------------------

UPDATE staging.priority_roles
SET priority_lvl = 3
WHERE role_id = 3;
