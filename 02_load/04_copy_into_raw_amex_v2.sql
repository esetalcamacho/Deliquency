-- ============================================================
-- Script : 04_copy_into_raw_amex_v2.sql
-- Purpose: Load the new 20-column AMEX files (2026-09, 2026-10, 2026-11) into DLQ_RAW_AMEX
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: DLQ_FF_AMEX_CSV_V2 (01_setup/07), DLQ_STG_AMEX, DLQ_RAW_AMEX
-- Note   : Columns are mapped by position. No FORCE: already-loaded files are skipped.
--          RAW keeps every line (Report Filter, header, Total). CLEAN filters them later.
-- ============================================================

USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

COPY INTO DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX (
  CARDMEMBER_ACCT_NO, EMPLOYEE_ID, FIRST_NAME, CARDMEMBER_STATUS, LAST_NAME,
  CARD_MARKET, CARD_REGION, ACCOUNT_TYPE, CARDMEMBER_EMAIL, METRICS,
  CLOSING_BALANCE, CURRENT_AMOUNT, DAY_30_AMOUNT, DAY_60_AMOUNT, DAY_90_AMOUNT,
  DAY_120_AMOUNT, DAY_150_AMOUNT, DAY_180_AMOUNT, DAY_210_PLUS_AMOUNT, TOTAL,
  SOURCE_FILE_NAME
)
FROM (
  SELECT
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10,
    $11, $12, $13, $14, $15, $16, $17, $18, $19, $20,
    SPLIT_PART(METADATA$FILENAME, '/', -1)   -- file name without path prefix
  FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
)
FILE_FORMAT = (FORMAT_NAME = 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV_V2')
PATTERN = '.*AMEX_Delinquency_.*[.]csv'
ON_ERROR = ABORT_STATEMENT;