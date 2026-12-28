-- Step 5: analytics view and tables
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PARTD_WH;
USE DATABASE PARTD_DB;

-------------------------------------------------------------------
-- National trend: a view (saved query) plus a table built from it.
-- The task in 06_task.sql rebuilds the table from this view.
-------------------------------------------------------------------
CREATE OR REPLACE VIEW ANALYTICS.V_NATIONAL_TREND AS
SELECT year,
       SUM(tot_drug_cst)                              AS total_cost,
       SUM(tot_clms)                                  AS claims,
       COUNT(DISTINCT generic_name)                   AS generic_drugs,
       ROUND(SUM(tot_drug_cst) / 1e9, 1)              AS cost_billions,
       ROUND(SUM(tot_drug_cst) / SUM(tot_clms), 2)    AS cost_per_claim,
       ROUND((SUM(tot_drug_cst)
              / LAG(SUM(tot_drug_cst)) OVER (ORDER BY year) - 1) * 100, 1) AS yoy_cost_pct
FROM CLEAN.PARTD_GEO_DRUG
WHERE geo_level = 'National'
GROUP BY year;

CREATE OR REPLACE TABLE ANALYTICS.NATIONAL_TREND AS
SELECT * FROM ANALYTICS.V_NATIONAL_TREND ORDER BY year;

SELECT * FROM ANALYTICS.NATIONAL_TREND ORDER BY year;

-------------------------------------------------------------------
-- Top 10 drugs by cost for every year (QUALIFY filters on the window function)
-------------------------------------------------------------------
CREATE OR REPLACE TABLE ANALYTICS.TOP_DRUGS_BY_YEAR AS
SELECT year,
       generic_name,
       SUM(tot_drug_cst) AS cost,
       RANK() OVER (PARTITION BY year ORDER BY SUM(tot_drug_cst) DESC) AS cost_rank
FROM CLEAN.PARTD_GEO_DRUG
WHERE geo_level = 'National'
GROUP BY year, generic_name
QUALIFY cost_rank <= 10;

-- The number 1 drug in each year.
-- Result: insulin glargine (most years to 2017), ledipasvir/sofosbuvir (2015), apixaban (2018-2024)
SELECT year, generic_name, ROUND(cost / 1e9, 2) AS cost_billions
FROM ANALYTICS.TOP_DRUGS_BY_YEAR
WHERE cost_rank = 1
ORDER BY year;

-------------------------------------------------------------------
-- Cost per claim for every state, ranked within each year
-------------------------------------------------------------------
CREATE OR REPLACE TABLE ANALYTICS.STATE_COST_PER_CLAIM AS
SELECT year,
       geo                                         AS state,
       SUM(tot_drug_cst)                           AS total_cost,
       SUM(tot_clms)                               AS claims,
       ROUND(SUM(tot_drug_cst) / SUM(tot_clms), 2) AS cost_per_claim,
       RANK() OVER (PARTITION BY year
                    ORDER BY SUM(tot_drug_cst) / SUM(tot_clms) DESC) AS rank_high_to_low
FROM CLEAN.PARTD_GEO_DRUG
WHERE geo_level = 'State'
GROUP BY year, geo;

-- 2024: the 5 most expensive states, plus California and Pennsylvania.
-- Result: DC $286.80 (1st) ... California $179.82 (11th), Pennsylvania $167.70 (22nd)
SELECT state, cost_per_claim, rank_high_to_low
FROM ANALYTICS.STATE_COST_PER_CLAIM
WHERE year = 2024
  AND (rank_high_to_low <= 5 OR state IN ('California', 'Pennsylvania'))
ORDER BY rank_high_to_low;

-------------------------------------------------------------------
-- Cross-platform check against the Databricks build.
-- Result: 1,351,209 rows, $103.7B, $288.6B, $168.65 (exact match)
-------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM CLEAN.PARTD_GEO_DRUG)                          AS total_rows,
       (SELECT cost_billions FROM ANALYTICS.NATIONAL_TREND WHERE year = 2013)  AS cost_2013_bn,
       (SELECT cost_billions FROM ANALYTICS.NATIONAL_TREND WHERE year = 2024)  AS cost_2024_bn,
       (SELECT cost_per_claim FROM ANALYTICS.NATIONAL_TREND WHERE year = 2024) AS cost_per_claim_2024;
