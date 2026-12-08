USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Compare Nov snapshot: already loaded (RAW) vs new staged file
-- Grouped by status and market (aggregated, no PII)
WITH old_nov AS (
    SELECT
        cardmember_status,
        card_market,
        TRY_TO_NUMBER(
            REPLACE(REPLACE(REPLACE(TRIM(closing_balance), ',', ''), '(', '-'), ')', ''),
            38, 2) AS closing_balance
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
    WHERE source_file_name = 'AMEX_Delinquency_2026-11.csv'
      AND REGEXP_LIKE(TRIM(cardmember_acct_no), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
),
new_nov AS (
    SELECT
        $4 AS cardmember_status,
        $6 AS card_market,
        TRY_TO_NUMBER(
            REPLACE(REPLACE(REPLACE(TRIM($11), ',', ''), '(', '-'), ')', ''),
            38, 2) AS closing_balance
    FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
        (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2',
         PATTERN     => '.*AMEX_Delinquency_2026-11[.]csv')
    WHERE REGEXP_LIKE(TRIM($1), '[0-9]{4}-[0-9]{6}-[0-9]{5}')
),
old_agg AS (
    SELECT cardmember_status, card_market,
           COUNT(*) AS old_rows, SUM(closing_balance) AS old_balance
    FROM old_nov GROUP BY ALL
),
new_agg AS (
    SELECT cardmember_status, card_market,
           COUNT(*) AS new_rows, SUM(closing_balance) AS new_balance
    FROM new_nov GROUP BY ALL
)
SELECT
    COALESCE(o.cardmember_status, n.cardmember_status) AS cardmember_status,
    COALESCE(o.card_market, n.card_market)             AS card_market,
    COALESCE(o.old_rows, 0)                            AS old_rows,
    COALESCE(n.new_rows, 0)                            AS new_rows,
    COALESCE(n.new_rows, 0) - COALESCE(o.old_rows, 0)  AS diff_rows,
    COALESCE(o.old_balance, 0)                         AS old_balance,
    COALESCE(n.new_balance, 0)                         AS new_balance,
    COALESCE(n.new_balance, 0) - COALESCE(o.old_balance, 0) AS diff_balance
FROM old_agg o
FULL OUTER JOIN new_agg n
  ON  o.cardmember_status = n.cardmember_status
  AND o.card_market       = n.card_market
WHERE COALESCE(n.new_rows, 0) <> COALESCE(o.old_rows, 0)
   OR ABS(COALESCE(n.new_balance, 0) - COALESCE(o.old_balance, 0)) > 1
ORDER BY ABS(COALESCE(n.new_balance, 0) - COALESCE(o.old_balance, 0)) DESC;