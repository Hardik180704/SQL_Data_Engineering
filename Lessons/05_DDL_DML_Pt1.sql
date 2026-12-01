CREATE DATABASE IF NOT EXISTS jobs_mart;

SHOW DATABASES;

-- DROP DATABASE IF EXISTS jobs_mart;

SELECT
    *
FROM
    information_schema.schemata;

USE jobs_mart;

CREATE SCHEMA IF NOT EXISTS staging;

-- DROP SCHEMA IF EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.preferred_roles (
    role_id INT PRIMARY KEY,
    role_name VARCHAR
);

SELECT
    *
FROM
    information_schema.tables
WHERE table_catalog = 'jobs_mart';

-- DROP TABLE IF EXISTS staging.preferred_roles;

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

ALTER TABLE staging.preferred_roles
ADD COLUMN preferred_role BOOLEAN;

-- ALTER TABLE staging.preferred_roles
-- DROP COLUMN preferred_role;

UPDATE staging.preferred_roles
SET preferred_role = TRUE
WHERE role_name IN ('Data Engineer', 'Senior Data Engineer', 'Lead Data Engineer', 'Data Engineering Manager', 'Data Architect');

ALTER TABLE staging.preferred_roles
RENAME TO priority_roles;

SELECT
    *
FROM
    staging.priority_roles;

ALTER TABLE staging.priority_roles
RENAME COLUMN preferred_role TO priority_lvl;

ALTER TABLE staging.priority_roles
ALTER COLUMN priority_lvl TYPE INT;

UPDATE staging.priority_roles
SET priority_lvl = 3
WHERE role_id = 3;