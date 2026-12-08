USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Backup of current view definitions before any change (Option B)
SELECT 'DLQ_CLEAN_AMEX' AS view_name,
       GET_DDL('VIEW', 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_CLEAN_AMEX') AS ddl
UNION ALL
SELECT 'DLQ_MATCHED_AMEX',
       GET_DDL('VIEW', 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_MATCHED_AMEX')
UNION ALL
SELECT 'DLQ_REJECTED_AMEX',
       GET_DDL('VIEW', 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_REJECTED_AMEX');

  -- DLQ_CLEAN_AMEX

  create or replace view DLQ_CLEAN_AMEX(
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
) as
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
    -- Remove the "Total" row (NULL-safe)
    WHERE NOT (
        COALESCE(UPPER(TRIM(CARDMEMBER_ACCT_NO)) LIKE 'TOTAL%', FALSE)
        OR COALESCE(UPPER(TRIM(FIRST_NAME)) = 'TOTAL', FALSE)
    )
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
    -- Cycle start: one month before the cycle end (assumes cycle closes on day 10)
    DATEADD(month, -1, DATEADD(day, 9, report_month)) AS cycle_start_date,
    -- Cycle end: day 10 of the report month (assumption, not yet verified)
    DATEADD(day, 9, report_month)                     AS cycle_end_date,
    card_market,
    account_type
FROM typed;

-- DLQ_MATCHED_AMEX

create or replace view DLQ_MATCHED_AMEX(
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
	ACCOUNT_TYPE,
	AMEX_ID,
	AMEX_EMAIL,
	MATCHED_EMPLOYEE_ID,
	MATCH_METHOD,
	HR_SOURCE,
	WORKER_STATUS,
	TERM_DATE,
	MANAGER_ID,
	MANAGER_NAME,
	N1_AREA,
	N1_LEADER,
	N2_AREA,
	COST_CENTER_NAME,
	REJECT_REASON,
	ASSIGNMENT_STATUS,
	DATA_WARNING
) as
WITH hr AS (
    SELECT EMPLOYEE_ID,
           LOWER(TRIM(MEDTRONIC_EMAIL)) AS hr_email,
           'ACTIVE'                     AS hr_source,
           WORKER_STATUS,
           NULL::DATE                   AS term_date,
           MANAGER_ID, MANAGER_NAME,
           N1_SOLID_LINE_ORG, N2_SOLID_LINE_ORG, COST_CENTER_NAME
    FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT EMPLOYEE_ID,
           LOWER(TRIM(MEDTRONIC_EMAIL)),
           'TERMED',
           WORKER_STATUS,
           TERM_DATE,
           MANAGER_ID, MANAGER_NAME,
           N1_SOLID_LINE_ORG, N2_SOLID_LINE_ORG, COST_CENTER_NAME
    FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
),
-- One row per email: how many active/termed employees share it
email_lkp AS (
    SELECT hr_email,
           COUNT_IF(hr_source = 'ACTIVE')                    AS n_active,
           COUNT_IF(hr_source = 'TERMED')                    AS n_termed,
           MAX(IFF(hr_source = 'ACTIVE', EMPLOYEE_ID, NULL)) AS active_id,
           MAX(IFF(hr_source = 'TERMED', EMPLOYEE_ID, NULL)) AS termed_id
    FROM hr
    WHERE hr_email IS NOT NULL AND hr_email <> ''
    GROUP BY hr_email
),
base AS (
    SELECT c.*,
           NULLIF(TRIM(c.EMPLOYEE_ID), '')  AS amex_id,
           NULLIF(LOWER(TRIM(c.EMAIL)), '') AS amex_email
    FROM DLQ_CLEAN_AMEX c
),
resolved AS (
    SELECT b.*,
           hid.hr_email AS id_match_email,
           e.n_active,
           e.n_termed,
           CASE
               WHEN hid.EMPLOYEE_ID IS NOT NULL       THEN hid.EMPLOYEE_ID
               WHEN e.n_active = 1                    THEN e.active_id   -- Option A: active preferred
               WHEN e.n_active = 0 AND e.n_termed = 1 THEN e.termed_id
           END AS matched_employee_id,
           CASE
               WHEN hid.EMPLOYEE_ID IS NOT NULL                           THEN 'ID'
               WHEN e.n_active = 1 OR (e.n_active = 0 AND e.n_termed = 1) THEN 'EMAIL'
           END AS match_method
    FROM base b
    LEFT JOIN hr        hid ON hid.EMPLOYEE_ID = b.amex_id
    LEFT JOIN email_lkp e   ON e.hr_email      = b.amex_email
)
SELECT
    r.* EXCLUDE (id_match_email, n_active, n_termed),
    h.hr_source,
    h.WORKER_STATUS,
    h.term_date,
    h.MANAGER_ID,
    h.MANAGER_NAME,
    TRIM(REGEXP_SUBSTR(h.N1_SOLID_LINE_ORG, '^[^(]*'))                  AS n1_area,
    REGEXP_SUBSTR(h.N1_SOLID_LINE_ORG, '\\(([^()]*)\\)$', 1, 1, 'e', 1) AS n1_leader,
    TRIM(REGEXP_SUBSTR(h.N2_SOLID_LINE_ORG, '^[^(]*'))                  AS n2_area,
    h.COST_CENTER_NAME,
    -- Invalid data only; NULL = row goes to dashboard
    CASE
        WHEN r.amex_id IS NULL AND r.amex_email IS NULL                  THEN 'NO_KEY'
        WHEN r.matched_employee_id IS NULL
             AND (r.n_active > 1 OR (r.n_active = 0 AND r.n_termed > 1)) THEN 'AMBIGUOUS_EMAIL'
        WHEN r.HAS_AMOUNT_PARSE_ERROR                                    THEN 'AMOUNT_PARSE_ERROR'
    END AS reject_reason,
    -- Balance ownership (UNMATCHED rows are no longer rejected)
    CASE
        WHEN r.matched_employee_id IS NOT NULL                THEN 'EMPLOYEE'
        WHEN UPPER(r.CARDMEMBER_STATUS) = 'ACTIVE ACCOUNT'    THEN 'NO_HR_ACTIVE_CARD'
        WHEN UPPER(r.CARDMEMBER_STATUS) = 'CANCELLED ACCOUNT' THEN 'NO_HR_CANCELLED_CARD'
        ELSE 'NO_HR_OTHER'                                    -- safety net for new statuses
    END AS assignment_status,
    -- Row is kept but flagged
    CASE
        WHEN r.match_method = 'EMAIL' AND r.n_active = 1 AND r.n_termed > 0 THEN 'EMAIL_ACTIVE_PREFERRED'
        WHEN r.match_method = 'EMAIL'                                       THEN 'EMAIL_RECOVERED'
        WHEN r.match_method = 'ID' AND r.amex_email IS NOT NULL
             AND r.amex_email <> r.id_match_email                           THEN 'ID_EMAIL_MISMATCH'
    END AS data_warning
FROM resolved r
LEFT JOIN hr h ON h.EMPLOYEE_ID = r.matched_employee_id;

-- DLQ_REJECTED_AMEX

create or replace view DLQ_REJECTED_AMEX(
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
	AMEX_ID,
	AMEX_EMAIL,
	MATCHED_EMPLOYEE_ID,
	MATCH_METHOD,
	HR_SOURCE,
	WORKER_STATUS,
	TERM_DATE,
	MANAGER_ID,
	MANAGER_NAME,
	N1_AREA,
	N1_LEADER,
	N2_AREA,
	COST_CENTER_NAME,
	REJECT_REASON,
	ASSIGNMENT_STATUS,
	DATA_WARNING
) as
SELECT *
FROM DLQ_MATCHED_AMEX
WHERE reject_reason IS NOT NULL;