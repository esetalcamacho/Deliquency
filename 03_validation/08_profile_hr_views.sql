-- =====================================================================
-- 08_profile_hr_views.sql
-- Purpose : Monthly sanity checks on HR views before AMEX matching
--           (counts only, no employee-level data returned)
-- =====================================================================
USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- 1) HR key uniqueness and snapshot freshness
SELECT 'ACTIVE' AS source,
       COUNT(*)                               AS total_rows,
       COUNT(DISTINCT EMPLOYEE_ID)            AS distinct_ids,
       COUNT(DISTINCT LOWER(MEDTRONIC_EMAIL)) AS distinct_emails,
       COUNT(DISTINCT SNAPSHOT_DATE)          AS snapshots,
       MAX(SNAPSHOT_DATE)                     AS last_snapshot
FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
UNION ALL
SELECT 'TERMED',
       COUNT(*), COUNT(DISTINCT EMPLOYEE_ID), COUNT(DISTINCT LOWER(MEDTRONIC_EMAIL)),
       COUNT(DISTINCT SNAPSHOT_DATE), MAX(SNAPSHOT_DATE)
FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
UNION ALL
-- Employees present in both views (e.g., rehires)
SELECT 'IN_BOTH',
       COUNT(DISTINCT a.EMPLOYEE_ID), NULL, NULL, NULL, NULL
FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW a
JOIN PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW t
  ON a.EMPLOYEE_ID = t.EMPLOYEE_ID;

-- 2) Email gap: NULL/blank emails vs. emails shared by 2+ employees
WITH hr AS (
    SELECT 'ACTIVE' AS source, EMPLOYEE_ID, LOWER(TRIM(MEDTRONIC_EMAIL)) AS email
    FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT 'TERMED', EMPLOYEE_ID, LOWER(TRIM(MEDTRONIC_EMAIL))
    FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
),
dup AS (
    SELECT email
    FROM hr
    WHERE email IS NOT NULL AND email <> ''
    GROUP BY email
    HAVING COUNT(DISTINCT EMPLOYEE_ID) > 1
)
SELECT
    source,
    COUNT_IF(email IS NULL OR email = '')      AS null_or_blank_emails,
    COUNT_IF(email IN (SELECT email FROM dup)) AS rows_with_shared_email
FROM hr
GROUP BY source
ORDER BY source;