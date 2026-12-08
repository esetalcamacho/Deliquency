-- Purpose: Validate DLQ_CLEAN_AMEX against DLQ_RAW_AMEX, per source file (aggregates only).
-- Scope: Read-only. No HR data. Reusable every month without edits.

USE ROLE DEV_PA_COE_FIN_RW;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

WITH raw_rows AS (
    SELECT
        SOURCE_FILE_NAME,
        (   COALESCE(UPPER(TRIM(CARDMEMBER_ACCT_NO)) LIKE 'TOTAL%', FALSE)
         OR COALESCE(UPPER(TRIM(FIRST_NAME)) = 'TOTAL', FALSE)
        )                                                                   AS is_total_row,
        TRY_TO_DECIMAL(
            NULLIF(TRIM(REPLACE(REPLACE(REPLACE(REPLACE(CLOSING_BALANCE, '$', ''), ',', ''), '(', '-'), ')', '')), ''),
            38, 2
        )                                                                   AS closing_balance
    FROM DLQ_RAW_AMEX
),
raw_agg AS (
    SELECT
        SOURCE_FILE_NAME,
        COUNT_IF(is_total_row)                                              AS total_rows_in_raw,
        COUNT_IF(NOT is_total_row)                                          AS expected_clean_rows,
        SUM(IFF(is_total_row, closing_balance, NULL))                       AS total_row_closing_balance
    FROM raw_rows
    GROUP BY SOURCE_FILE_NAME
),
clean_agg AS (
    SELECT
        SOURCE_FILE_NAME,
        COUNT(*)                                                            AS clean_rows,
        COUNT_IF(has_amount_parse_error)                                    AS parse_error_rows,
        SUM(closing_balance)                                                AS clean_closing_balance,
        COUNT(*) - COUNT(DISTINCT cardmember_acct_no)                       AS duplicate_account_rows,
        COUNT_IF(
            closing_balance IS NOT NULL
            AND closing_balance <> COALESCE(current_amount, 0) + COALESCE(day_30_amount, 0)
                                 + COALESCE(day_60_amount, 0)  + COALESCE(day_90_amount, 0)
                                 + COALESCE(day_120_amount, 0) + COALESCE(day_150_amount, 0)
                                 + COALESCE(day_180_amount, 0) + COALESCE(day_210_plus_amount, 0)
        )                                                                   AS closing_vs_buckets_mismatch_rows,
        COUNT_IF(closing_balance < 0)                                       AS negative_closing_rows
    FROM DLQ_CLEAN_AMEX
    GROUP BY SOURCE_FILE_NAME
),
j AS (
    SELECT
        r.SOURCE_FILE_NAME,
        r.total_rows_in_raw,
        r.expected_clean_rows,
        r.total_row_closing_balance,
        COALESCE(c.clean_rows, 0)                    AS clean_rows,
        COALESCE(c.parse_error_rows, 0)              AS parse_error_rows,
        c.clean_closing_balance,
        COALESCE(c.duplicate_account_rows, 0)        AS duplicate_account_rows,
        COALESCE(c.closing_vs_buckets_mismatch_rows, 0) AS closing_vs_buckets_mismatch_rows,
        COALESCE(c.negative_closing_rows, 0)         AS negative_closing_rows
    FROM raw_agg r
    LEFT JOIN clean_agg c
        ON r.SOURCE_FILE_NAME = c.SOURCE_FILE_NAME
)
SELECT SOURCE_FILE_NAME, '1_clean_rows_equal_raw_minus_total' AS check_name,
       clean_rows::NUMBER(38,2) AS actual_value, expected_clean_rows::NUMBER(38,2) AS expected_value,
       IFF(clean_rows = expected_clean_rows, 'PASS', 'FAIL') AS status
FROM j
UNION ALL
SELECT SOURCE_FILE_NAME, '2_exactly_one_total_row',
       total_rows_in_raw::NUMBER(38,2), 1::NUMBER(38,2),
       IFF(total_rows_in_raw = 1, 'PASS', 'FAIL')
FROM j
UNION ALL
SELECT SOURCE_FILE_NAME, '3_no_amount_parse_errors',
       parse_error_rows::NUMBER(38,2), 0::NUMBER(38,2),
       IFF(parse_error_rows = 0, 'PASS', 'FAIL')
FROM j
UNION ALL
-- Check 4: CLEAN closing_balance sum vs source "Total" row (tolerance: 1.00 USD)
SELECT SOURCE_FILE_NAME, '4_closing_balance_sum_vs_total_row_tol_1usd',
       clean_closing_balance::NUMBER(38,2), total_row_closing_balance::NUMBER(38,2),
       CASE
           WHEN total_row_closing_balance IS NULL THEN 'NO_TOTAL_VALUE'
           WHEN clean_closing_balance = total_row_closing_balance THEN 'PASS'
           WHEN ABS(clean_closing_balance - total_row_closing_balance) <= 1.00 THEN 'PASS_WITHIN_TOLERANCE'
           ELSE 'FAIL'
       END
FROM j
UNION ALL
SELECT SOURCE_FILE_NAME, '5_duplicate_account_rows',
       duplicate_account_rows::NUMBER(38,2), 0::NUMBER(38,2), 'INFO'
FROM j
UNION ALL
SELECT SOURCE_FILE_NAME, '6_closing_vs_buckets_mismatch_rows',
       closing_vs_buckets_mismatch_rows::NUMBER(38,2), 0::NUMBER(38,2), 'INFO'
FROM j
UNION ALL
SELECT SOURCE_FILE_NAME, '7_negative_closing_rows',
       negative_closing_rows::NUMBER(38,2), 0::NUMBER(38,2), 'INFO'
FROM j
ORDER BY SOURCE_FILE_NAME, check_name;