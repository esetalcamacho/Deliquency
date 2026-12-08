-- =====================================================================
-- 09_profile_unresolved_high_balance.sql
-- Purpose : Profile ACTIVE accounts with balance >= 100K that could not be
--           matched to HR by ID or email (counts only, no amounts per person)
-- =====================================================================
USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

WITH hr_all AS (
    SELECT TRIM(EMPLOYEE_ID) AS employee_id,
           NULLIF(LOWER(TRIM(MEDTRONIC_EMAIL)), '') AS hr_email
    FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT TRIM(EMPLOYEE_ID),
           NULLIF(LOWER(TRIM(MEDTRONIC_EMAIL)), '')
    FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
),
hr_ids    AS (SELECT DISTINCT employee_id FROM hr_all),
hr_emails AS (SELECT DISTINCT hr_email FROM hr_all WHERE hr_email IS NOT NULL),
focus AS (
    SELECT c.*
    FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_CLEAN_AMEX c
    LEFT JOIN hr_ids    h ON h.employee_id = c.employee_id
    LEFT JOIN hr_emails e ON e.hr_email    = c.email
    WHERE c.employee_id IS NOT NULL
      AND h.employee_id IS NULL
      AND e.hr_email    IS NULL
      AND c.email LIKE '%@medtronic.com'
      AND c.cardmember_status = 'ACTIVE ACCOUNT'
      AND NOT c.is_all_zero
      AND c.closing_balance >= 100000
)
SELECT
    report_month,
    card_region,
    CASE WHEN REGEXP_LIKE(employee_id, '[0-9]+')
         THEN 'NUMERIC_LEN_' || LENGTH(employee_id)
         ELSE 'NON_NUMERIC' END                         AS id_format,
    -- Approximate pattern: first.last in the local part of the email
    CASE WHEN REGEXP_LIKE(SPLIT_PART(email, '@', 1), '[a-z]+[.][a-z]+')
         THEN 'FIRST_DOT_LAST' ELSE 'OTHER_PATTERN' END AS email_pattern,
    COUNT(*)                           AS row_count,
    COUNT(DISTINCT cardmember_acct_no) AS distinct_accounts,
    COUNT(DISTINCT employee_id)        AS distinct_ids,
    COUNT(DISTINCT email)              AS distinct_emails
FROM focus
GROUP BY ALL
ORDER BY report_month, card_region, id_format, email_pattern;