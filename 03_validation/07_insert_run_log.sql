-- =====================================================================
-- 07_insert_run_log.sql
-- Purpose : Log one row per report month with row counts per layer
-- Idempotent: months already present in DLQ_RUN_LOG are skipped
-- =====================================================================
USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

INSERT INTO DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG
    (source_file_name, report_month, raw_rows, clean_rows, matched_rows,
     employee_rows, unassigned_rows, rejected_rows, total_balance, status, notes)
WITH r AS (
    -- RAW rows per source file (not the whole table)
    SELECT source_file_name, COUNT(*) AS raw_rows
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
    GROUP BY source_file_name
),
c AS (
    SELECT source_file_name, report_month, COUNT(*) AS clean_rows
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_CLEAN_AMEX
    GROUP BY source_file_name, report_month
),
m AS (
    SELECT report_month,
           COUNT(*)                                  AS matched_rows,
           COUNT_IF(assignment_status = 'EMPLOYEE')  AS employee_rows,
           COUNT_IF(assignment_status <> 'EMPLOYEE') AS unassigned_rows,
           COUNT_IF(reject_reason IS NOT NULL)       AS rejected_rows,
           SUM(closing_balance)                      AS total_balance
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_MATCHED_AMEX
    GROUP BY report_month
)
SELECT
    c.source_file_name,
    c.report_month,
    r.raw_rows,
    c.clean_rows,
    m.matched_rows,
    m.employee_rows,
    m.unassigned_rows,
    m.rejected_rows,
    m.total_balance,
    IFF(r.raw_rows IS NOT NULL
        AND c.clean_rows = m.matched_rows
        AND m.rejected_rows = 0, 'OK', 'CHECK')   AS status,
    'Monthly load; HR live join'                  AS notes
FROM c
JOIN m      ON m.report_month     = c.report_month
LEFT JOIN r ON r.source_file_name = c.source_file_name
-- Skip months already logged (prevents duplicates on re-run)
WHERE NOT EXISTS (
    SELECT 1
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG l
    WHERE l.report_month = c.report_month
);

-- Review the log
SELECT * FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG ORDER BY run_id;