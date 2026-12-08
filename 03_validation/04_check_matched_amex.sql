USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Distribution by assignment status, reject reason, warning and match method
-- Control: SUM(row_count) must equal CLEAN row count for the month (Oct 2026 = 69,944)
SELECT assignment_status,
       match_method,
       reject_reason,
       data_warning,
       COUNT(*)             AS row_count,
       SUM(closing_balance) AS total_balance
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_MATCHED_AMEX
GROUP BY ALL
ORDER BY assignment_status, row_count DESC;