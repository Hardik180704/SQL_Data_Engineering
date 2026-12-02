-- duckdb dw_marts.duckdb -c ".read build_marts.sql"

-- Step 1: DW - Create star schema tables
.read 01_create_tables_dw.sql

-- Step 2: Load the data from CSV files into the data warehouse tables
.read 02_load_schema_dw.sql