# Medicare Part D Drug Costs in Snowflake

A personal portfolio project that loads 12 years of real CMS Medicare Part D data into Snowflake, cleans and checks it, builds analytics tables, and shows the results in a Streamlit app. The same analysis was built first in Databricks ([medicare-claims-databricks](https://github.com/krupali1112patel-arch/medicare-claims-databricks)), and the Snowflake results match it exactly.

Built on a Snowflake trial account (Enterprise edition, AWS US West). The data is public and summarized by drug and state, with no patient-level records.

![Streamlit app](images/streamlit_app.png)

## Data

[Medicare Part D Prescribers by Geography and Drug](https://data.cms.gov/provider-summary-by-type-of-service/medicare-part-d-prescribers/medicare-part-d-prescribers-by-geography-and-drug), 2013 to 2024. That's 12 yearly CSV files, 175 MB in total, with 1,351,209 rows. Each row is one drug in one year, either nationally or for one state. The CSVs aren't stored here because of their size: download them from the CMS page above.

## Tools

Snowflake (Snowsight, Workspaces), Snowflake SQL, internal stages, `COPY INTO`, Time Travel, zero-copy cloning, role-based access control, tasks, Streamlit in Snowflake, Python (pandas).

## How it's built

| Layer | What it holds |
| --- | --- |
| `RAW` | The 12 CSVs loaded as text with `COPY INTO`, plus each row's source file name |
| `CLEAN` | Typed columns, year taken from the file name, plain column names |
| `ANALYTICS` | National trend, top 10 drugs per year, and cost per claim by state |

| File | What it does |
| --- | --- |
| `sql/01_setup.sql` | XSMALL warehouse with 60-second auto-suspend, a 20-credit resource monitor, and the database and schemas |
| `sql/02_load.sql` | File format, internal stage, and `COPY INTO` with `MATCH_BY_COLUMN_NAME` and `INCLUDE_METADATA` |
| `sql/03_clean.sql` | Cleans and types the data with `TRY_TO_NUMBER` and `TRY_TO_DOUBLE`, then runs quality checks |
| `sql/04_analytics.sql` | Builds the analytics view and tables with `LAG`, `RANK` and `QUALIFY` |
| `sql/05_features.sql` | Time Travel, `UNDROP`, zero-copy clone, an analyst role, and result cache tests |
| `sql/06_task.sql` | A scheduled task that rebuilds the national trend table |
| `streamlit/streamlit_app.py` | Streamlit app with metric cards, a cost trend, and a state comparison |

## Data quality

- `COPY INTO` loaded all 12 files: 106,757 rows in 2013 to 117,661 in 2024. Every row has a drug name and a cost.
- CMS hides beneficiary counts between 1 and 10. That left 17,702 blank counts in 2013 and 21,951 in 2024, which were kept as NULL, not zero.
- No blank costs, no duplicate drug rows, and no cost values that failed to convert.

## Cross-platform check

| Measure | Databricks | Snowflake |
| --- | --- | --- |
| Total rows | 1,351,209 | 1,351,209 |
| Gross drug cost, 2013 | $103.7B | $103.7B |
| Gross drug cost, 2024 | $288.6B | $288.6B |
| Cost per claim, 2024 | $168.65 | $168.65 |

## Findings

- Gross Part D drug cost nearly tripled, from $103.7B in 2013 to $288.6B in 2024, while cost per claim more than doubled ($75.73 to $168.65).
- The top drug changed over time. Insulin glargine led most years through 2017. The hepatitis C drug ledipasvir/sofosbuvir led in 2015 ($7.0B). Apixaban has led every year since 2018, rising from $5.0B to $20.8B.
- In 2024, the highest cost per claim was in the District of Columbia ($286.80), followed by Hawaii, New York, Alaska and Connecticut. California ranked 11th ($179.82) and Pennsylvania 22nd ($167.70), close to the US figure.

## Snowflake features tested

- **Time Travel:** deleted the 2024 row, then restored it from the table's earlier version (12 → 11 → 12 rows). `UNDROP` brought back a dropped table with all 120 rows.
- **Zero-copy clone:** cloned the whole database instantly with the same 1,351,209 rows, then dropped the clone.
- **Role-based access:** a `PARTD_ANALYST` role, rolled up to SYSADMIN, can read `ANALYTICS` but gets "does not exist or not authorized" on `RAW`. The first test passed by mistake because secondary roles were on by default. Turning them off with `USE SECONDARY ROLES NONE` confirmed the block.
- **Result cache:** the same query ran in 570 ms the first time and 164 ms the second.
- **Task:** `REFRESH_NATIONAL_TREND` (monthly cron schedule, left suspended to save credits) succeeded in about 2 seconds when run manually.

![Role-based access test](images/role_error.png)

## Limitations

- Costs are gross and don't reflect manufacturer rebates, so real net spending is lower.
- CMS changed some methods over the years, so small year-to-year differences should be read with care.
- This ran on a 30-day trial account, so the app and tables won't stay live after the trial ends. The screenshots show them running.
