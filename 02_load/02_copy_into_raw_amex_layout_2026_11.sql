USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Load AMEX files using the 2026-11 layout (19 columns, new field order).
-- Columns are mapped by name; amounts stay as VARCHAR (parsed in CLEAN).
-- The 'Total' summary row is loaded as-is and excluded later in CLEAN.
-- No FORCE: already-loaded files are skipped (prevents duplicates).
COPY INTO DLQ_RAW_AMEX (
    CARDMEMBER_ACCT_NO,
    EMPLOYEE_ID,
    FIRST_NAME,
    CARDMEMBER_STATUS,
    LAST_NAME,
    CARD_MARKET,
    CARD_REGION,
    ACCOUNT_TYPE,
    CARDMEMBER_EMAIL,
    METRICS,
    CLOSING_BALANCE,
    CURRENT_AMOUNT,
    DAY_30_AMOUNT,
    DAY_60_AMOUNT,
    DAY_90_AMOUNT,
    DAY_120_AMOUNT,
    DAY_150_AMOUNT,
    DAY_180_AMOUNT,
    DAY_210_PLUS_AMOUNT,
    SOURCE_FILE_NAME
)
FROM (
    SELECT
        $1,  $2,  $3,  $4,  $5,  $6,  $7,  $8,  $9,  $10,
        $11, $12, $13, $14, $15, $16, $17, $18, $19,
        METADATA$FILENAME
    FROM @DLQ_STG_AMEX
)
FILE_FORMAT = (FORMAT_NAME = 'DLQ_FF_AMEX_CSV')
PATTERN     = '.*AMEX_Delinquency_2026-11\\.csv'
ON_ERROR    = 'ABORT_STATEMENT';

-- Verify: row count per file (Nov count includes the 'Total' row)
SELECT
    SOURCE_FILE_NAME,
    COUNT(*)                                    AS row_count,
    COUNT_IF(CARDMEMBER_ACCT_NO = 'Total')      AS total_rows,
    COUNT_IF(CARD_MARKET IS NOT NULL)           AS rows_with_market
FROM DLQ_RAW_AMEX
GROUP BY SOURCE_FILE_NAME
ORDER BY SOURCE_FILE_NAME;