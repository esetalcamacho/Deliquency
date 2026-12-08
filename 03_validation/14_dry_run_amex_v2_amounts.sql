USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Dry run with accounting-format parsing: "(39.00)" -> -39.00 (aggregated, no PII)
WITH parsed AS (
    SELECT
        METADATA$FILENAME AS file_name,
        $11 AS closing_balance_raw,
        TRY_TO_NUMBER(
            REPLACE(REPLACE(REPLACE(TRIM($11), ',', ''), '(', '-'), ')', ''),
            38, 2) AS closing_balance
    FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
        (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2',
         PATTERN     => '.*AMEX_Delinquency_[0-9]{4}-[0-9]{2}[.]csv')
    WHERE REGEXP_LIKE(TRIM($1), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
)
SELECT
    file_name,
    COUNT(*)                                                         AS card_rows,
    SUM(closing_balance)                                             AS total_closing_balance,
    COUNT_IF(closing_balance < 0)                                    AS negative_balance_rows,
    COUNT_IF(closing_balance_raw IS NOT NULL
             AND closing_balance IS NULL)                            AS closing_balance_parse_errors
FROM parsed
GROUP BY file_name
ORDER BY file_name;