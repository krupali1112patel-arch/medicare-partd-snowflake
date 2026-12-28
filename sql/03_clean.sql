-- Step 4: clean and type the data, then run quality checks
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PARTD_WH;
USE DATABASE PARTD_DB;

-- TRY_TO_NUMBER / TRY_TO_DOUBLE return NULL instead of failing on bad values
CREATE OR REPLACE TABLE CLEAN.PARTD_GEO_DRUG AS
SELECT
  REGEXP_SUBSTR(source_file, '(\\d{4})\\.csv$', 1, 1, 'e', 1)::INT AS year,
  prscrbr_geo_lvl                                  AS geo_level,
  prscrbr_geo_desc                                 AS geo,
  UPPER(TRIM(brnd_name))                           AS brand_name,
  UPPER(TRIM(gnrc_name))                           AS generic_name,
  TRY_TO_NUMBER(REPLACE(tot_prscrbrs, ',', ''))    AS tot_prscrbrs,
  TRY_TO_NUMBER(REPLACE(tot_clms, ',', ''))        AS tot_clms,
  TRY_TO_DOUBLE(REPLACE(tot_30day_fills, ',', '')) AS tot_30day_fills,
  TRY_TO_DOUBLE(REPLACE(tot_drug_cst, ',', ''))    AS tot_drug_cst,
  TRY_TO_NUMBER(REPLACE(tot_benes, ',', ''))       AS tot_benes,
  opioid_drug_flag                                 AS opioid_flag,
  antbtc_drug_flag                                 AS antibiotic_flag,
  antpsyct_drug_flag                               AS antipsychotic_flag
FROM RAW.PARTD_GEO_DRUG;

-- Check 1: blank (suppressed) values by year
-- Result: 17,702 blank beneficiary counts in 2013, 21,951 in 2024, no blank costs (same as Databricks)
-- Note: ROWS is a reserved word in Snowflake, so the count is named row_count
SELECT year,
       COUNT(*)                       AS row_count,
       COUNT_IF(tot_benes IS NULL)    AS blank_benes,
       COUNT_IF(tot_drug_cst IS NULL) AS blank_cost
FROM CLEAN.PARTD_GEO_DRUG
GROUP BY year
ORDER BY year;

-- Check 2: the same drug listed twice for one place and year. Result: 0
SELECT COUNT(*) AS duplicate_groups
FROM (
  SELECT year, geo_level, geo, brand_name, generic_name, COUNT(*) AS n
  FROM CLEAN.PARTD_GEO_DRUG
  GROUP BY ALL
  HAVING n > 1
);

-- Check 3: cost values that were filled in but failed to convert. Result: 0
SELECT COUNT_IF(tot_drug_cst IS NOT NULL
                AND TRY_TO_DOUBLE(REPLACE(tot_drug_cst, ',', '')) IS NULL) AS bad_cost_values
FROM RAW.PARTD_GEO_DRUG;
