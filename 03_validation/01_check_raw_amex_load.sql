-- ============================================================
-- Script : 01_check_raw_amex_load.sql
-- Purpose: Post-load check on DLQ_RAW_AMEX (counts only, no values)
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: 02_load/01_copy_into_raw_amex.sql
-- Note   : Run after every monthly load
-- ============================================================

USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;

SELECT
  SOURCE_FILE_NAME,
  COUNT(*)                                   AS total_rows,
  COUNT_IF(EMPLOYEE_ID IS NULL)              AS null_employee_id,
  COUNT_IF(CARDMEMBER_EMAIL IS NULL)         AS null_email,
  COUNT_IF(CONTAINS(CARDMEMBER_EMAIL, '�'))  AS rows_with_bad_email
FROM DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX
GROUP BY SOURCE_FILE_NAME;