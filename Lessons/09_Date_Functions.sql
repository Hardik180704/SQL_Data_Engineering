/*
================================================================================
DATE FUNCTIONS — BRIEF NOTES FOR BEGINNERS
================================================================================

THE DATE/TIME TYPES

  DATE        just the calendar day          2024-03-15
  TIME        just the clock time            14:30:00
  TIMESTAMP   date + time, no zone           2024-03-15 14:30:00
  TIMESTAMPTZ date + time WITH time zone
              (stored in UTC, displayed in the session's zone)

THE TOOLBOX

  ::DATE / ::TIME / ::TIMESTAMP
      Casts a timestamp to a simpler type — "throw away" the part
      you don't need. 2024-03-15 14:30 -> DATE gives 2024-03-15.

  EXTRACT(part FROM date)  (also DATE_PART)
      Pulls out ONE piece as a NUMBER: year, month, day, hour...
      Use when grouping/adding by a single part:
      EXTRACT(MONTH FROM '2024-03-15') -> 3

  DATE_TRUNC('unit', date)
      Chops everything finer than 'unit' down to zero:
      DATE_TRUNC('month', '2024-03-15 14:30') -> 2024-03-01 00:00:00
      Returns a real DATE/TIMESTAMP bucket — perfect for building
      timelines (per month, per quarter...) that sort correctly.

  EXTRACT vs DATE_TRUNC — which one?
      EXTRACT  -> you want a NUMBER to group by (month 3 of every year
                  lumped together)
      TRUNCATE -> you want a TIMELINE bucket (March 2024 as its own row)

  AT TIME ZONE
      Converts between time zones. Applied twice, it translates:
      ts AT TIME ZONE 'UTC' AT TIME ZONE 'EST'
      = "read the stored time as UTC, show it in New York time".
      First AT TIME ZONE: turn timestamp -> timestamptz (attach zone).
      Second: convert to the target zone.

  INTERVAL — add or subtract durations:
      date + INTERVAL '30 days',  date - INTERVAL '2 months'
      (see 02_Data_Types.sql)

GOTCHA — dates compare as text only if written 'YYYY-MM-DD' (ISO format).
Anything else and '1-2-2024' vs '01/02/2024' chaos begins. Stick to ISO.
================================================================================
*/

-- ---------------------------------------------------------------------------
-- 1. CASTING — split a timestamp into its date and time parts
-- ---------------------------------------------------------------------------

SELECT 
    job_posted_date,
    job_posted_date::DATE AS date,
    job_posted_date::TIME AS time,
    job_posted_date::TIMESTAMP AS timestamp, 
	job_posted_date::TIMESTAMPTZ AS timestampz
FROM job_postings_fact
LIMIT 10;

-- ---------------------------------------------------------------------------
-- 2. EXTRACT — pull out year/month as NUMBERS, then count postings
--    per calendar month (e.g. every March of any year grouped together)
-- ---------------------------------------------------------------------------

SELECT 
    EXTRACT(YEAR FROM job_posted_date) AS job_posted_year,
    EXTRACT(MONTH FROM job_posted_date) AS job_posted_month,
    COUNT(job_id) AS job_count
FROM job_postings_fact
WHERE job_title_short = 'Data Engineer'
GROUP BY
    EXTRACT(YEAR FROM job_posted_date),
    EXTRACT(MONTH FROM job_posted_date)
ORDER BY
    job_posted_year,
    job_posted_month;

-- ---------------------------------------------------------------------------
-- 3. DATE_TRUNC — chop the timestamp down to a unit's start
--    (2024-03-15 14:30 -> month -> 2024-03-01 00:00)
-- ---------------------------------------------------------------------------

SELECT 
    job_posted_date,
    DATE_TRUNC('year', job_posted_date) AS truncated_year,
    DATE_TRUNC('quarter', job_posted_date) AS truncated_quarter,
    DATE_TRUNC('month', job_posted_date) AS truncated_month,
    DATE_TRUNC('week', job_posted_date) AS truncated_week,
    DATE_TRUNC('day', job_posted_date) AS truncated_day,
    DATE_TRUNC('hour', job_posted_date) AS truncated_hour
FROM job_postings_fact
ORDER BY RANDOM()
LIMIT 10;

-- Timeline use: one row per MONTH (in order), unlike EXTRACT which
-- lumps every March together. Same result as the EXTRACT filter,
-- written with DATE_TRUNC = '2024-01-01 00:00:00'
SELECT 
    DATE_TRUNC('month', job_posted_date) AS job_posted_month,
    COUNT(job_id) AS job_count
FROM job_postings_fact
WHERE 
    job_title_short = 'Data Engineer' AND
    DATE_TRUNC('year', job_posted_date) = '2024-01-01'
--    EXTRACT(YEAR FROM job_posted_date) = 2024
GROUP BY
    DATE_TRUNC('month', job_posted_date)
ORDER BY
    job_posted_month;

-- ---------------------------------------------------------------------------
-- 4. TIME ZONES — convert UTC-stored times to local (New York) time
--    Chain: attach 'UTC' first, then translate to 'EST'
-- ---------------------------------------------------------------------------

SELECT
    '2026-01-01 00:00:00+00'::TIMESTAMPTZ AT TIME ZONE 'EST';

SELECT
    job_title_short,
    job_location,
    job_posted_date AT TIME ZONE 'UTC' AT TIME ZONE 'EST'
FROM   
    job_postings_fact
WHERE 
    job_location LIKE 'New York, NY';

-- Business question: "what local hour do companies post jobs?"
-- Convert to EST, extract just the hour, count postings per hour
SELECT
    EXTRACT(HOUR FROM job_posted_date AT TIME ZONE 'UTC' AT TIME ZONE 'EST') AS job_posted_hour,
    COUNT(job_id)
FROM   
    job_postings_fact
WHERE 
    job_location LIKE 'New York, NY'
GROUP BY 
   EXTRACT(HOUR FROM job_posted_date AT TIME ZONE 'UTC' AT TIME ZONE 'EST')
ORDER BY 
    job_posted_hour;
