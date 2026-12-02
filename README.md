# Data Engineering Projects

Hands-on projects to reinforce core data engineering concepts from the SQL for Data Engineering course.

# Projects

## [Projects/1_EDA/](./Projects/1_EDA/) - Exploratory Data Analysis
![EDA Project Overview](Images/1_1_Project1_EDA.png)
SQL-driven analysis of data engineer job market trends using advanced querying techniques.

**Skills**: Complex joins, aggregations, analytical functions, data quality validation

### [Projects/2_WH_Mart_Build/](./Projects/2_WH_Mart_Build/) - Data Pipeline - Data Warehouse & Mart
![Data Pipeline Architecture](Images/1_2_Project2_Data_Pipeline.png)
End-to-end ETL pipeline transforming raw CSV files into a star schema data warehouse and analytical data marts.

**Skills**: Dimensional modeling, ETL pipeline development, data mart architecture, production practices

# Lessons

The [Lessons/](./Lessons/) folder is numbered in the recommended study and revision order. Every lesson starts with a beginner-friendly notes block explaining its concepts in plain language:

| # | Lesson | Topics |
|---|--------|--------|
| 01 | [Data_Modelling](./Lessons/01_Data_Modelling.sql) | Fact & dimension tables, OLTP vs OLAP operations, star/snowflake/galaxy schemas, ETL vs ELT |
| 02 | [Data_Types](./Lessons/02_Data_Types.sql) | Type families, `typeof`, casting & `TRY_CAST` |
| 03 | [Joins](./Lessons/03_Joins.sql) | Inner, left, right, full outer, self, non-equi & multi-table joins |
| 04 | [Order_Execution](./Lessons/04_Order_Execution.sql) | Execution-order flowchart: `WHERE` → `GROUP BY` → `HAVING` → `ORDER BY` |
| 05 | [DDL_DML_Pt1](./Lessons/05_DDL_DML_Pt1.sql) | `CREATE` database/schema/table, `INSERT`, `UPDATE`, `ALTER` |
| 06 | [DDL_DML_Pt2](./Lessons/06_DDL_DML_Pt2.sql) | `CREATE TABLE AS`, views |
| 07 | [Case_Expressions](./Lessons/07_Case_Expressions.sql) | Conditional logic with `CASE` |
| 08 | [Test_NULL_Functions](./Lessons/08_Test_NULL_Functions.sql) | Text functions, `NULLIF`, `COALESCE` |
| 09 | [Date_Functions](./Lessons/09_Date_Functions.sql) | Date & time functions |
| 10 | [Subquery_CTE](./Lessons/10_Subquery_CTE.sql) | Subqueries in `SELECT`/`FROM`/`HAVING`, CTEs |
| 11 | [Nested_Functions](./Lessons/11_Nested_Functions.sql) | Arrays, structs, maps, JSON |
| 12 | [Set_Operators](./Lessons/12_Set_Operators.sql) | `UNION`, `EXCEPT`, `INTERSECT` |
| 13 | [Window_Functions](./Lessons/13_Window_Functions.sql) | Analytical window functions |