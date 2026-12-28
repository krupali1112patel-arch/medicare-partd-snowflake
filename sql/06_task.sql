-- Step 7: a scheduled task that rebuilds the national trend table on the 1st of each month
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PARTD_WH;
USE DATABASE PARTD_DB;

CREATE OR REPLACE TASK ANALYTICS.REFRESH_NATIONAL_TREND
  WAREHOUSE = PARTD_WH
  SCHEDULE = 'USING CRON 0 7 1 * * America/Los_Angeles'
AS
  CREATE OR REPLACE TABLE ANALYTICS.NATIONAL_TREND AS
  SELECT * FROM ANALYTICS.V_NATIONAL_TREND ORDER BY year;

-- New tasks start suspended. Run it once by hand; ALTER TASK ... RESUME would turn the schedule on.
EXECUTE TASK ANALYTICS.REFRESH_NATIONAL_TREND;

-- Check the run (the filter hides Snowflake's own background tasks). Result: SUCCEEDED in about 2 seconds.
SELECT name, state, scheduled_time, completed_time, error_message
FROM TABLE(PARTD_DB.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'REFRESH_NATIONAL_TREND'))
ORDER BY scheduled_time DESC
LIMIT 5;
