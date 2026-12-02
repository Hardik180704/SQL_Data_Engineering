-- duckdb dw_marts.duckdb -c ".read build_marts.sql"

-- Step 1: DW - Create star schema tables
.read 01_create_tables_dw.sql

-- Step 2: Load the data from CSV files into the data warehouse tables
.read 02_load_schema_dw.sql

-- Step 3: Mart - Create flat mart table (denormalized data warehouse)
.read 03_create_flat_mart.sql

-- Step 4: Mart - Create the skills mart tables
.read 04_create_skills_mart.sql

-- Step 5: Mart - Create the priority mart (dimension + snapshot tables)
.read 05_create_priority_mart.sql

-- Step 6: Mart - Update the priority mart
.read 06_update_priority_mart.sql