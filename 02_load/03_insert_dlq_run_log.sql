USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;

-- Register every file loaded in RAW that does not yet have an 'OK' record in the run log.
-- Nothing to edit: file name and month are read from RAW.
-- Guard: files already registered as 'OK' are skipped (safe to run more than once).
-- A file previously marked 'REPLACED' is registered again if its new data is in RAW.
INSERT INTO DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG (
    RUN_ID, RUN_TS, RUN_BY, SOURCE_FILE_NAME, REPORT_MONTH,
    RAW_ROWS, CLEAN_ROWS, MATCHED_ROWS, EMPLOYEE_ROWS, UNASSIGNED_ROWS,
    REJECTED_ROWS, TOTAL_BALANCE, STATUS, NOTES
)
WITH raw_files AS (
    SELECT
        SOURCE_FILE_NAME,
        COUNT(*) AS raw_rows,
        -- First day of the month found in the file name (YYYY-MM)
        TRY_TO_DATE(REGEXP_SUBSTR(SOURCE_FILE_NAME, '[0-9]{4}-[0-9]{2}') || '-01', 'YYYY-MM-DD') AS report_month
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
    GROUP BY SOURCE_FILE_NAME
),
clean_files AS (
    SELECT SOURCE_FILE_NAME, COUNT(*) AS clean_rows
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_CLEAN_AMEX
    GROUP BY SOURCE_FILE_NAME
),
matched_files AS (
    SELECT
        SOURCE_FILE_NAME,
        COUNT(*)                                  AS matched_rows,
        COUNT_IF(assignment_status = 'EMPLOYEE')  AS employee_rows,
        COUNT_IF(assignment_status <> 'EMPLOYEE') AS unassigned_rows,
        COUNT_IF(reject_reason IS NOT NULL)       AS rejected_rows,
        SUM(closing_balance)                      AS total_balance
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_MATCHED_AMEX
    GROUP BY SOURCE_FILE_NAME
),
pending AS (
    SELECT r.*
    FROM raw_files r
    WHERE r.report_month IS NOT NULL
      AND NOT EXISTS (
          SELECT 1
            FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG l
           WHERE l.SOURCE_FILE_NAME = r.SOURCE_FILE_NAME
             AND l.STATUS = 'OK'
      )
)
SELECT
    (SELECT COALESCE(MAX(RUN_ID), 0) FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG)
        + ROW_NUMBER() OVER (ORDER BY p.report_month),
    CURRENT_TIMESTAMP(),
    CURRENT_USER(),
    p.SOURCE_FILE_NAME,
    p.report_month,
    p.raw_rows,
    COALESCE(c.clean_rows, 0),
    COALESCE(m.matched_rows, 0),
    COALESCE(m.employee_rows, 0),
    COALESCE(m.unassigned_rows, 0),
    COALESCE(m.rejected_rows, 0),
    m.total_balance,
    'OK',
    'Auto-registered from RAW; HR live join'
FROM pending p
LEFT JOIN clean_files   c ON c.SOURCE_FILE_NAME = p.SOURCE_FILE_NAME
LEFT JOIN matched_files m ON m.SOURCE_FILE_NAME = p.SOURCE_FILE_NAME;

-- Verify: full run log
SELECT *
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG
ORDER BY RUN_ID;