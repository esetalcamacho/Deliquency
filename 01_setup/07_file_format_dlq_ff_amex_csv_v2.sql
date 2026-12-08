USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- CSV format for the new 20-column AMEX layout (preamble + header + totals row)
-- Positional read; non-account rows are filtered by pattern, not by SKIP_HEADER
CREATE FILE FORMAT IF NOT EXISTS DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2
    TYPE                           = CSV
    FIELD_DELIMITER                = ','
    FIELD_OPTIONALLY_ENCLOSED_BY   = '"'
    SKIP_HEADER                    = 0
    ENCODING                       = 'WINDOWS1252'
    ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE
    TRIM_SPACE                     = TRUE
    EMPTY_FIELD_AS_NULL            = TRUE
    COMMENT                        = 'AMEX delinquency CSV, 20-column layout with Report Filter preamble';

-- Dry run: read staged files without loading (aggregated, no PII)
-- Positions: $1 acct, $2 employee_id, $11 closing_balance, $20 total
SELECT
    METADATA$FILENAME                                                   AS file_name,
    COUNT(*)                                                            AS card_rows,
    COUNT_IF($2 IS NULL)                                                AS rows_without_employee_id,
    SUM(TRY_TO_NUMBER(REPLACE($11, ',', ''), 38, 2))                    AS total_closing_balance,
    COUNT_IF($11 IS NOT NULL
             AND TRY_TO_NUMBER(REPLACE($11, ',', ''), 38, 2) IS NULL)   AS closing_balance_parse_errors,
    SUM(TRY_TO_NUMBER(REPLACE($20, ',', ''), 38, 2))                    AS total_column_sum
FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
    (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2',
     PATTERN     => '.*AMEX_Delinquency_[0-9]{4}-[0-9]{2}[.]csv')
WHERE REGEXP_LIKE(TRIM($1), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
GROUP BY file_name
ORDER BY file_name;