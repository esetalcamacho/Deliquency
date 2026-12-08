USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- MATCHED layer: AMEX rows enriched with HR data.
-- 2026-11-17 changes:
--   * Added CARD_MARKET and ACCOUNT_TYPE (inherited from CLEAN via c.*).
--     They MUST be declared right after CYCLE_END_DATE because the
--     column list maps names by position.
--   * COPY GRANTS keeps existing privileges on replace.
--   * Match logic unchanged.
-- 2026-11-19 changes:
--   * Added reject reason NOT_BASIC_CARD: only BASIC CARD MEMBER accounts
--     go to the dashboard. It is checked last, so existing reasons keep priority.
-- 2026-11-25 changes:
--   * Added EMPLOYEE_NAME (HR WORKER_LEGAL_NAME) for the employee list (FR-09).
--     HR IDs are sensitive and must not be shown in reports.
--   * Added RESOLVED_EMAIL: HR email first, AMEX email only if corporate.
--   * Added KEY_QUALITY_FLAG: data auto-filled from HR is flagged for follow-up.
--   * New columns are appended at the end (positional column names).
--   * Match, reject and assignment logic unchanged.
-- 2026-12-03 changes:
--   * Added WORKER_STATUS_LABEL (Active, On Leave, Terminated, Not found in HR)
--     and WORKER_STATUS_SORT (display order for slicers).
--   * New columns are appended at the end (45 columns in total).
--   * Match, reject, assignment and key quality logic unchanged.
CREATE OR REPLACE VIEW DLQ_MATCHED_AMEX (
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
    DATA_WARNING,
    EMPLOYEE_NAME,
    RESOLVED_EMAIL,
    KEY_QUALITY_FLAG,
    WORKER_STATUS_LABEL,
    WORKER_STATUS_SORT
)
COPY GRANTS
AS
WITH hr AS (
    SELECT EMPLOYEE_ID,
           LOWER(TRIM(MEDTRONIC_EMAIL)) AS hr_email,
           'ACTIVE'                     AS hr_source,
           WORKER_STATUS,
           NULL::DATE                   AS term_date,
           MANAGER_ID, MANAGER_NAME,
           N1_SOLID_LINE_ORG, N2_SOLID_LINE_ORG, COST_CENTER_NAME,
           WORKER_LEGAL_NAME
    FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT EMPLOYEE_ID,
           LOWER(TRIM(MEDTRONIC_EMAIL)),
           'TERMED',
           WORKER_STATUS,
           TERM_DATE,
           MANAGER_ID, MANAGER_NAME,
           N1_SOLID_LINE_ORG, N2_SOLID_LINE_ORG, COST_CENTER_NAME,
           WORKER_LEGAL_NAME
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
        -- Only BASIC CARD MEMBER accounts go to the dashboard (checked last)
        WHEN r.ACCOUNT_TYPE IS DISTINCT FROM 'BASIC CARD MEMBER'         THEN 'NOT_BASIC_CARD'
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
             AND r.amex_email <> h.hr_email                                 THEN 'ID_EMAIL_MISMATCH'
    END AS data_warning,
    -- Employee display name from HR (IDs are sensitive and must not be shown)
    h.WORKER_LEGAL_NAME AS employee_name,
    -- Final corporate email: HR first, then AMEX only if corporate
    CASE
        WHEN h.hr_email IS NOT NULL AND h.hr_email <> '' THEN h.hr_email
        WHEN r.amex_email LIKE '%@medtronic.com'         THEN r.amex_email
    END AS resolved_email,
    -- Key completeness: data auto-filled from HR is flagged for follow-up in AMEX
    CASE
        WHEN r.matched_employee_id IS NULL           THEN 'NOT_RESOLVED'
        WHEN r.amex_id IS NULL                       THEN 'ID_FILLED_FROM_HR'
        WHEN r.match_method = 'EMAIL'                THEN 'AMEX_ID_NOT_IN_HR'
        WHEN r.amex_email IS NULL                    THEN 'EMAIL_FILLED_FROM_HR'
        WHEN r.amex_email NOT LIKE '%@medtronic.com' THEN 'NON_CORP_EMAIL_REPLACED'
        WHEN r.amex_email <> h.hr_email              THEN 'EMAIL_DIFFERS_FROM_HR'
        ELSE 'OK'
    END AS key_quality_flag,
    -- Worker status in business language (termed rows come from the termed HR view)
    CASE
        WHEN h.hr_source IS NULL                THEN 'Not found in HR'
        WHEN h.hr_source = 'TERMED'             THEN 'Terminated'
        WHEN UPPER(h.WORKER_STATUS) = 'ACTIVE'  THEN 'Active'
        WHEN UPPER(h.WORKER_STATUS) = 'ON LEAVE' THEN 'On Leave'
        ELSE 'Other'                                -- safety net for new statuses
    END AS worker_status_label,
    -- Display order for slicers
    CASE
        WHEN h.hr_source IS NULL                THEN 4
        WHEN h.hr_source = 'TERMED'             THEN 3
        WHEN UPPER(h.WORKER_STATUS) = 'ACTIVE'  THEN 1
        WHEN UPPER(h.WORKER_STATUS) = 'ON LEAVE' THEN 2
        ELSE 5
    END AS worker_status_sort
FROM resolved r
LEFT JOIN hr h ON h.EMPLOYEE_ID = r.matched_employee_id;

-- Verify 1: rows and balance per month and reject reason.
-- Expected: NULL (dashboard) = 68,130 / 68,740 / 69,149 rows
--           NOT_BASIC_CARD   = 15 rows per month
SELECT
    report_month,
    reject_reason,
    COUNT(*)                       AS row_count,
    ROUND(SUM(closing_balance), 2) AS total_balance
FROM DLQ_MATCHED_AMEX
GROUP BY report_month, reject_reason
ORDER BY report_month, reject_reason;

-- Verify 4: new worker status label, November dashboard rows (no personal data)
-- Expected: Active 38,874 / On Leave 982 / Terminated 19,159 / Not found in HR 10,134
SELECT
    worker_status_sort,
    worker_status_label,
    COUNT(*)                       AS row_count,
    ROUND(SUM(closing_balance), 2) AS total_balance
FROM DLQ_MATCHED_AMEX
WHERE report_month = '2026-11-01'
  AND reject_reason IS NULL
GROUP BY worker_status_sort, worker_status_label
ORDER BY worker_status_sort;