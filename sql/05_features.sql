-- Step 6: Snowflake features (Time Travel, UNDROP, zero-copy clone, role-based access, result cache)
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PARTD_WH;
USE DATABASE PARTD_DB;

-------------------------------------------------------------------
-- A. Time Travel: undo a mistake
-------------------------------------------------------------------
DELETE FROM ANALYTICS.NATIONAL_TREND WHERE year = 2024;   -- the "mistake"
SET del_id = LAST_QUERY_ID();                              -- remember which query did it

SELECT COUNT(*) FROM ANALYTICS.NATIONAL_TREND;                                -- 11 rows now
SELECT COUNT(*) FROM ANALYTICS.NATIONAL_TREND BEFORE (STATEMENT => $del_id);  -- 12 rows before

INSERT INTO ANALYTICS.NATIONAL_TREND
SELECT * FROM ANALYTICS.NATIONAL_TREND BEFORE (STATEMENT => $del_id)
WHERE year = 2024;                                         -- put 2024 back

SELECT COUNT(*) FROM ANALYTICS.NATIONAL_TREND;             -- 12 rows again

-- A dropped table can come back too
DROP TABLE ANALYTICS.TOP_DRUGS_BY_YEAR;
UNDROP TABLE ANALYTICS.TOP_DRUGS_BY_YEAR;
SELECT COUNT(*) FROM ANALYTICS.TOP_DRUGS_BY_YEAR;          -- 120 rows (10 drugs x 12 years)

-------------------------------------------------------------------
-- B. Zero-copy clone: a full test copy in seconds
-------------------------------------------------------------------
CREATE OR REPLACE DATABASE PARTD_DEV CLONE PARTD_DB;
SELECT COUNT(*) FROM PARTD_DEV.CLEAN.PARTD_GEO_DRUG;       -- same 1,351,209 rows
DROP DATABASE PARTD_DEV;                                   -- clean up
USE DATABASE PARTD_DB;                                     -- creating the clone switched the session to PARTD_DEV

-------------------------------------------------------------------
-- C. Role-based access: analysts see results, not raw data
-------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS PARTD_ANALYST;
GRANT USAGE ON WAREHOUSE PARTD_WH TO ROLE PARTD_ANALYST;
GRANT USAGE ON DATABASE PARTD_DB TO ROLE PARTD_ANALYST;
GRANT USAGE ON SCHEMA PARTD_DB.ANALYTICS TO ROLE PARTD_ANALYST;
GRANT SELECT ON ALL TABLES IN SCHEMA PARTD_DB.ANALYTICS TO ROLE PARTD_ANALYST;
GRANT ROLE PARTD_ANALYST TO ROLE SYSADMIN;                 -- custom roles roll up to SYSADMIN

-- Run these together: secondary roles are on by default and would let ACCOUNTADMIN through
USE ROLE PARTD_ANALYST;
USE SECONDARY ROLES NONE;
SELECT CURRENT_ROLE(), CURRENT_SECONDARY_ROLES();          -- PARTD_ANALYST, no secondary roles
SELECT COUNT(*) FROM PARTD_DB.ANALYTICS.NATIONAL_TREND;    -- works: 12
SELECT COUNT(*) FROM PARTD_DB.RAW.PARTD_GEO_DRUG;          -- fails on purpose: does not exist or not authorized

USE ROLE ACCOUNTADMIN;                                     -- switch back
USE SECONDARY ROLES ALL;

-------------------------------------------------------------------
-- D. Result cache: run twice, the second run is faster (570 ms, then 164 ms)
-------------------------------------------------------------------
SELECT * FROM ANALYTICS.V_NATIONAL_TREND ORDER BY year;
SELECT * FROM ANALYTICS.V_NATIONAL_TREND ORDER BY year;
