USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Backup RAW before replacing Oct/Nov and adding the TOTAL column
-- IF NOT EXISTS: never overwrite an existing backup (idempotent re-runs)
CREATE TABLE IF NOT EXISTS DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX_BKP_20261119
    CLONE DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX;

-- Verify backup matches source per source file (aggregated, no PII)
SELECT 'SOURCE' AS tbl, source_file_name,
       COUNT(*) AS row_count,
       COUNT_IF(cardmember_acct_no IS NULL OR TRIM(cardmember_acct_no) = '') AS rows_without_acct,
       SUM(TRY_TO_NUMBER(REPLACE(closing_balance, ',', ''), 38, 2)) AS total_balance
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
GROUP BY source_file_name
UNION ALL
SELECT 'BACKUP' AS tbl, source_file_name,
       COUNT(*),
       COUNT_IF(cardmember_acct_no IS NULL OR TRIM(cardmember_acct_no) = ''),
       SUM(TRY_TO_NUMBER(REPLACE(closing_balance, ',', ''), 38, 2))
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX_BKP_20261119
GROUP BY source_file_name
ORDER BY source_file_name, tbl;