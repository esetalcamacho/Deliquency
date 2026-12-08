USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Profile UNMATCHED rows by ID pattern and test if a leading-zero fix would match HR (counts only)
WITH hr_ids AS (
    SELECT EMPLOYEE_ID FROM PROD_HR_DB.GLOBAL.ACTIVE_WKR_LISTING_VW
    UNION ALL
    SELECT EMPLOYEE_ID FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW
),
u AS (
    SELECT amex_id,
           amex_email,
           CLOSING_BALANCE,
           CASE
               WHEN amex_id IS NULL                 THEN 'NO_ID'
               WHEN amex_id RLIKE '^[0-9]+$'        THEN 'NUMERIC'
               ELSE 'HAS_LETTERS_OR_SYMBOLS'
           END AS id_pattern,
           LENGTH(amex_id) AS id_length
    FROM DLQ_MATCHED_AMEX
    WHERE reject_reason = 'UNMATCHED'
)
SELECT
    u.id_pattern,
    u.id_length,
    COUNT(*)                                        AS row_count,
    COUNT(DISTINCT u.amex_id)                       AS distinct_ids,
    SUM(u.CLOSING_BALANCE)                          AS total_balance,
    COUNT_IF(z.EMPLOYEE_ID IS NOT NULL)             AS would_match_without_leading_zeros,
    COUNT_IF(SPLIT_PART(u.amex_email, '@', 2) LIKE '%medtronic%') AS medtronic_domain_email
FROM u
LEFT JOIN hr_ids z
       ON z.EMPLOYEE_ID = LTRIM(u.amex_id, '0')
GROUP BY ALL
ORDER BY row_count DESC;


USE SECONDARY ROLES ALL;

-- Check the termination date window covered by the termed HR view (aggregates only)
SELECT MIN(TERM_DATE)                AS earliest_term_date,
       MAX(TERM_DATE)                AS latest_term_date,
       COUNT(*)                      AS termed_rows,
       COUNT_IF(TERM_DATE IS NULL)   AS null_term_date
FROM PROD_HR_DB.GLOBAL.TERMED_WKR_LISTING_VW;