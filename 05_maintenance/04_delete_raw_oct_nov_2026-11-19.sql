USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Remove the old Oct/Nov loads from RAW (backup: DLQ_RAW_AMEX_BKP_20261119, 140,109 rows validated)
DELETE FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
WHERE SOURCE_FILE_NAME IN ('AMEX_Delinquency_2026-10.csv', 'AMEX_Delinquency_2026-11.csv');

-- Keep the run log history, but mark the old loads as replaced so they do not block the reload
UPDATE DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG
SET STATUS = 'REPLACED',
    NOTES  = COALESCE(NOTES || ' | ', '') || 'Replaced on 2026-11-19: file regenerated with the correct Bill Date range'
WHERE SOURCE_FILE_NAME IN ('AMEX_Delinquency_2026-10.csv', 'AMEX_Delinquency_2026-11.csv')
  AND STATUS = 'OK';

-- Verify: RAW must have 0 rows for both files; run log must show REPLACED; backup must remain intact
SELECT 'RAW' AS source, 'Oct/Nov rows left' AS detail, COUNT(*) AS row_count
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
WHERE SOURCE_FILE_NAME IN ('AMEX_Delinquency_2026-10.csv', 'AMEX_Delinquency_2026-11.csv')
UNION ALL
SELECT 'RUN_LOG', SOURCE_FILE_NAME || ' | ' || COALESCE(STATUS, 'NULL'), COUNT(*)
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG
GROUP BY SOURCE_FILE_NAME, STATUS
UNION ALL
SELECT 'RAW_BKP_20261119', 'ALL FILES', COUNT(*)
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX_BKP_20261119
ORDER BY 1, 2;