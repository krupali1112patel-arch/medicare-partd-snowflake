-- Steps 2 and 3: stage the 12 yearly CSVs and load them with COPY INTO
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PARTD_WH;
USE SCHEMA PARTD_DB.RAW;

-------------------------------------------------------------------
-- File format and internal stage
-------------------------------------------------------------------
CREATE OR REPLACE FILE FORMAT csv_header_ff
  TYPE = CSV
  PARSE_HEADER = TRUE                     -- read column names from the first row
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE              -- blank (suppressed) values become NULL
  ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE; -- needed to add the file name column

CREATE OR REPLACE STAGE partd_stage
  FILE_FORMAT = csv_header_ff
  DIRECTORY = (ENABLE = TRUE);

-- The 12 CSVs were uploaded to the stage in Snowsight (Stages > PARTD_STAGE > + Files)
LIST @partd_stage;

-- Count and size of the staged files. Result: 12 files, 175 MB
SELECT COUNT(*) AS files, ROUND(SUM("size") / 1e6, 1) AS total_mb
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

-------------------------------------------------------------------
-- Raw table: every column loaded as text first
-------------------------------------------------------------------
CREATE OR REPLACE TABLE RAW.PARTD_GEO_DRUG (
  prscrbr_geo_lvl     STRING,
  prscrbr_geo_cd      STRING,
  prscrbr_geo_desc    STRING,
  brnd_name           STRING,
  gnrc_name           STRING,
  tot_prscrbrs        STRING,
  tot_clms            STRING,
  tot_30day_fills     STRING,
  tot_drug_cst        STRING,
  tot_benes           STRING,
  opioid_drug_flag    STRING,
  opioid_la_drug_flag STRING,
  antbtc_drug_flag    STRING,
  antpsyct_drug_flag  STRING,
  source_file         STRING              -- filled by INCLUDE_METADATA below
);

-- Match columns by name, so a different column order in one year doesn't matter.
-- Files already loaded are skipped if this runs again.
COPY INTO RAW.PARTD_GEO_DRUG
  FROM @partd_stage
  FILE_FORMAT = (FORMAT_NAME = 'csv_header_ff')
  MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
  INCLUDE_METADATA = (source_file = METADATA$FILENAME)
  ON_ERROR = ABORT_STATEMENT;

-- Check the load by year (year taken from the end of the file name).
-- Result: 106,757 rows (2013) to 117,661 (2024), 1,351,209 in total, matching Databricks
SELECT REGEXP_SUBSTR(source_file, '(\\d{4})\\.csv$', 1, 1, 'e', 1) AS year,
       COUNT(*)              AS rows_loaded,
       COUNT(gnrc_name)      AS rows_with_drug_name,
       COUNT(tot_drug_cst)   AS rows_with_cost
FROM RAW.PARTD_GEO_DRUG
GROUP BY 1
ORDER BY 1;
