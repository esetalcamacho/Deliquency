USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Rows excluded from the dashboard due to invalid data (FR-04 rejection log)
-- 2026-11-19 changes:
--   * Recreated because Snowflake freezes the column list of SELECT * at creation time;
--     the view was out of sync with DLQ_MATCHED_AMEX (37 vs 39 columns).
--   * COPY GRANTS keeps existing privileges on replace
--   * If DLQ_MATCHED_AMEX changes its columns, run this script again.
CREATE OR REPLACE VIEW DLQ_REJECTED_AMEX
COPY GRANTS
AS
SELECT *
FROM DLQ_MATCHED_AMEX
WHERE reject_reason IS NOT NULL;

-- Verify: rejected rows per file, compared with the run log, plus column count (expected 39)
SELECT
    r.SOURCE_FILE_NAME,
    r.REPORT_MONTH,
    COUNT(*)                                AS rejected_rows,
    ANY_VALUE(l.REJECTED_ROWS)              AS run_log_rejected_rows,
    COUNT_IF(r.CARD_MARKET IS NOT NULL)     AS rows_with_market,
    (SELECT COUNT(*)
       FROM DEV_PA_COE_FIN_DB.INFORMATION_SCHEMA.COLUMNS
      WHERE TABLE_SCHEMA = 'DELINQUENCY'
        AND TABLE_NAME   = 'DLQ_REJECTED_AMEX') AS column_count
FROM DLQ_REJECTED_AMEX r
LEFT JOIN DLQ_RUN_LOG l
       ON l.SOURCE_FILE_NAME = r.SOURCE_FILE_NAME
      AND l.STATUS = 'OK'
GROUP BY r.SOURCE_FILE_NAME, r.REPORT_MONTH
ORDER BY r.REPORT_MONTH;