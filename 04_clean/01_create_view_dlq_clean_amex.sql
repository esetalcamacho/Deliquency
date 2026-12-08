USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- CLEAN layer for AMEX delinquency files.
-- 2026-11-17 changes:
--   * Added CARD_MARKET and ACCOUNT_TYPE (new in 2026-11 layout; NULL for 2026-10)
--   * Email placeholder 'NOT AVAILABLE' is now treated as NULL
--   * COPY GRANTS keeps existing privileges on replace
-- 2026-11-19 changes:
--   * CYCLE_START_DATE now starts on day 11 of the previous month (Bill Date range is day 11 to day 10)
--   * 2026-11-19: new 20-column layout; WHERE now keeps only rows matching the card number pattern
CREATE OR REPLACE VIEW DLQ_CLEAN_AMEX (
    SOURCE_FILE_NAME,
    LOAD_TS,
    CARDMEMBER_ACCT_NO,
    EMPLOYEE_ID,
    EMAIL,
    CARD_REGION,
    CARDMEMBER_STATUS,
    CLOSING_BALANCE,
    CURRENT_AMOUNT,
    DAY_30_AMOUNT,
    DAY_60_AMOUNT,
    DAY_90_AMOUNT,
    DAY_120_AMOUNT,
    DAY_150_AMOUNT,
    DAY_180_AMOUNT,
    DAY_210_PLUS_AMOUNT,
    IS_ALL_ZERO,
    HAS_AMOUNT_PARSE_ERROR,
    REPORT_MONTH,
    CYCLE_START_DATE,
    CYCLE_END_DATE,
    CARD_MARKET,
    ACCOUNT_TYPE
)
COPY GRANTS
AS
WITH src AS (
    SELECT
        SOURCE_FILE_NAME,
        LOAD_TS,
        TRIM(CARDMEMBER_ACCT_NO)                         AS cardmember_acct_no,
        NULLIF(TRIM(EMPLOYEE_ID), '')                    AS employee_id,
        -- Blank or 'NOT AVAILABLE' placeholder -> NULL
        NULLIF(NULLIF(LOWER(TRIM(CARDMEMBER_EMAIL)), ''), 'not available') AS email,
        CARD_REGION,
        CARDMEMBER_STATUS,
        NULLIF(TRIM(CARD_MARKET), '')                    AS card_market,
        NULLIF(TRIM(ACCOUNT_TYPE), '')                   AS account_type,
        -- Raw amounts: strip $ and commas, parentheses become negative sign
        REPLACE(REPLACE(REPLACE(REPLACE(CLOSING_BALANCE,     '$', ''), ',', ''), '(', '-'), ')', '') AS r1,
        REPLACE(REPLACE(REPLACE(REPLACE(CURRENT_AMOUNT,      '$', ''), ',', ''), '(', '-'), ')', '') AS r2,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_30_AMOUNT,       '$', ''), ',', ''), '(', '-'), ')', '') AS r3,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_60_AMOUNT,       '$', ''), ',', ''), '(', '-'), ')', '') AS r4,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_90_AMOUNT,       '$', ''), ',', ''), '(', '-'), ')', '') AS r5,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_120_AMOUNT,      '$', ''), ',', ''), '(', '-'), ')', '') AS r6,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_150_AMOUNT,      '$', ''), ',', ''), '(', '-'), ')', '') AS r7,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_180_AMOUNT,      '$', ''), ',', ''), '(', '-'), ')', '') AS r8,
        REPLACE(REPLACE(REPLACE(REPLACE(DAY_210_PLUS_AMOUNT, '$', ''), ',', ''), '(', '-'), ')', '') AS r9
    FROM DLQ_RAW_AMEX
    -- Keep only real card rows (format 0000-000000-00000).
    -- This also removes the Report Filter lines, the header and the "Total" row.
    WHERE REGEXP_LIKE(TRIM(CARDMEMBER_ACCT_NO), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
),
typed AS (
    SELECT
        s.*,
        TRY_TO_DECIMAL(NULLIF(TRIM(r1), ''), 38, 2) AS closing_balance,
        TRY_TO_DECIMAL(NULLIF(TRIM(r2), ''), 38, 2) AS current_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r3), ''), 38, 2) AS day_30_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r4), ''), 38, 2) AS day_60_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r5), ''), 38, 2) AS day_90_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r6), ''), 38, 2) AS day_120_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r7), ''), 38, 2) AS day_150_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r8), ''), 38, 2) AS day_180_amount,
        TRY_TO_DECIMAL(NULLIF(TRIM(r9), ''), 38, 2) AS day_210_plus_amount,
        -- First day of the month found in the file name (YYYY-MM)
        TRY_TO_DATE(REGEXP_SUBSTR(SOURCE_FILE_NAME, '[0-9]{4}-[0-9]{2}') || '-01', 'YYYY-MM-DD') AS report_month
    FROM src s
)
SELECT
    SOURCE_FILE_NAME,
    LOAD_TS,
    cardmember_acct_no,
    employee_id,
    email,
    CARD_REGION       AS card_region,
    CARDMEMBER_STATUS AS cardmember_status,
    closing_balance,
    current_amount,
    day_30_amount,
    day_60_amount,
    day_90_amount,
    day_120_amount,
    day_150_amount,
    day_180_amount,
    day_210_plus_amount,
    -- TRUE only when all 9 amounts are present and equal to zero
    COALESCE(
        LEAST(closing_balance, current_amount, day_30_amount, day_60_amount, day_90_amount,
              day_120_amount, day_150_amount, day_180_amount, day_210_plus_amount) = 0
        AND
        GREATEST(closing_balance, current_amount, day_30_amount, day_60_amount, day_90_amount,
                 day_120_amount, day_150_amount, day_180_amount, day_210_plus_amount) = 0,
        FALSE
    ) AS is_all_zero,
    -- TRUE when a non-blank raw amount could not be converted to a number
    (   (NULLIF(TRIM(r1), '') IS NOT NULL AND closing_balance     IS NULL)
     OR (NULLIF(TRIM(r2), '') IS NOT NULL AND current_amount      IS NULL)
     OR (NULLIF(TRIM(r3), '') IS NOT NULL AND day_30_amount       IS NULL)
     OR (NULLIF(TRIM(r4), '') IS NOT NULL AND day_60_amount       IS NULL)
     OR (NULLIF(TRIM(r5), '') IS NOT NULL AND day_90_amount       IS NULL)
     OR (NULLIF(TRIM(r6), '') IS NOT NULL AND day_120_amount      IS NULL)
     OR (NULLIF(TRIM(r7), '') IS NOT NULL AND day_150_amount      IS NULL)
     OR (NULLIF(TRIM(r8), '') IS NOT NULL AND day_180_amount      IS NULL)
     OR (NULLIF(TRIM(r9), '') IS NOT NULL AND day_210_plus_amount IS NULL)
    ) AS has_amount_parse_error,
    report_month,
    -- Cycle start: day 11 of the previous month (Bill Date range is day 11 to day 10)
    DATEADD(day, 1, DATEADD(month, -1, DATEADD(day, 9, report_month))) AS cycle_start_date,
    -- Cycle end: day 10 of the report month (confirmed by the Bill Date in the AMEX Report Filter)
    DATEADD(day, 9, report_month)                                      AS cycle_end_date,
    card_market,
    account_type
FROM typed;

-- Verify: per-month counts and reconciliation against the file's 'Total' row
WITH clean_sum AS (
    SELECT
        SOURCE_FILE_NAME,
        report_month,
        COUNT(*)                          AS clean_rows,
        SUM(closing_balance)              AS clean_closing_total,
        COUNT_IF(has_amount_parse_error)  AS parse_errors,
        COUNT_IF(email IS NULL)           AS rows_without_email,
        COUNT_IF(card_market IS NOT NULL) AS rows_with_market
    FROM DLQ_CLEAN_AMEX
    GROUP BY SOURCE_FILE_NAME, report_month
),
file_total AS (
    SELECT
        SOURCE_FILE_NAME,
        TRY_TO_DECIMAL(REPLACE(REPLACE(REPLACE(CLOSING_BALANCE, ',', ''), '(', '-'), ')', ''), 38, 2)
            AS file_closing_total
    FROM DLQ_RAW_AMEX
    WHERE UPPER(TRIM(CARDMEMBER_ACCT_NO)) LIKE 'TOTAL%'
)
SELECT
    c.*,
    f.file_closing_total,
    c.clean_closing_total - f.file_closing_total AS difference
FROM clean_sum c
LEFT JOIN file_total f USING (SOURCE_FILE_NAME)
ORDER BY c.report_month;