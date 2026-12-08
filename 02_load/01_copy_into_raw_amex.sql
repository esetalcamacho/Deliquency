-- ============================================================
-- Script : 01_copy_into_raw_amex.sql
-- Purpose: Load new staged monthly AMEX CSV files into DLQ_RAW_AMEX
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: 01_file_format, 02_stage, 03_table (01_setup)
-- Note   : Already-loaded files are skipped automatically
-- ============================================================

USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;

COPY INTO DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX (
  CARDMEMBER_ACCT_NO, FIRST_NAME, LAST_NAME, CARD_REGION, EMPLOYEE_ID,
  CARDMEMBER_STATUS, CARDMEMBER_EMAIL, METRICS, CLOSING_BALANCE,
  CURRENT_AMOUNT, DAY_30_AMOUNT, DAY_60_AMOUNT, DAY_90_AMOUNT,
  DAY_120_AMOUNT, DAY_150_AMOUNT, DAY_180_AMOUNT, DAY_210_PLUS_AMOUNT,
  SOURCE_FILE_NAME
)
FROM (
  SELECT
    $1, $2, $3, $4, $5, $6, $7, $8, $9,
    $10, $11, $12, $13, $14, $15, $16, $17,
    METADATA$FILENAME
  FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
)
FILE_FORMAT = (FORMAT_NAME = 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_CSV')
PATTERN = '.*AMEX_Delinquency_.*[.]csv'
ON_ERROR = ABORT_STATEMENT;