USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Profile the employee ID shared by the high-balance unmatched cards.
-- Returns counts only: no IDs, emails, names or amounts.
WITH hr AS (
    SELECT TRIM(EMPLOYEE_ID) AS hr_id, LOWER(TRIM(MEDTRONIC_EMAIL)) AS hr_email
    FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT TRIM(EMPLOYEE_ID), LOWER(TRIM(MEDTRONIC_EMAIL))
    FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
),
unmatched_high AS (
    SELECT c.employee_id
    FROM DLQ_CLEAN_AMEX c
    WHERE c.employee_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM hr WHERE hr.hr_id = c.employee_id)
      AND NOT EXISTS (SELECT 1 FROM hr WHERE hr.hr_email = c.email)
      AND c.closing_balance >= 100000
),
top_id AS (
    SELECT employee_id
    FROM unmatched_high
    GROUP BY employee_id
    ORDER BY COUNT(*) DESC
    LIMIT 1
)
SELECT
    (SELECT COUNT(*) FROM unmatched_high)          AS high_unmatched_rows,     -- expected 17
    COUNT(*)                                       AS total_cards_for_id,
    COUNT_IF(c.is_all_zero = FALSE)                AS cards_with_balance,
    COUNT_IF(c.is_all_zero = TRUE)                 AS cards_all_zero,
    COUNT_IF(c.closing_balance >= 100000)          AS cards_ge_100k,           -- expected 16
    COUNT(DISTINCT c.email)                        AS distinct_emails
FROM DLQ_CLEAN_AMEX c
JOIN top_id t ON c.employee_id = t.employee_id;