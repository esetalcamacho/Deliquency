USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Diagnose parse errors: column positions 8-20 only (no names, emails or account numbers)
SELECT
    METADATA$FILENAME AS file_name,
    $8  AS col08_account_type,
    $10 AS col10_metrics,
    $11 AS col11_closing_balance,
    $12 AS col12_current_amount,
    $19 AS col19_day_210_plus,
    $20 AS col20_total,
    COUNT(*) AS row_count
FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
    (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2',
     PATTERN     => '.*AMEX_Delinquency_2026-11[.]csv')
WHERE REGEXP_LIKE(TRIM($1), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
  AND $11 IS NOT NULL
  AND TRY_TO_NUMBER(REPLACE($11, ',', ''), 38, 2) IS NULL
GROUP BY ALL
ORDER BY row_count DESC
LIMIT 20;