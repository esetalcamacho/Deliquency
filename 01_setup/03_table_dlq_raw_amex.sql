-- ============================================================
-- Script : 03_table_dlq_raw_amex.sql
-- Purpose: Create RAW table for monthly AMEX delinquency files
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: 02_stage_dlq_stg_amex.sql (DLQ_STG_AMEX)
-- Note   : Column order must match the CSV column order
-- ============================================================

USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;

-- Never use OR REPLACE here: it would drop all loaded data
CREATE TABLE IF NOT EXISTS DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RAW_AMEX (
  CARDMEMBER_ACCT_NO   TEXT,
  FIRST_NAME           TEXT,
  LAST_NAME            TEXT,
  CARD_REGION          TEXT,
  EMPLOYEE_ID          TEXT,
  CARDMEMBER_STATUS    TEXT,
  CARDMEMBER_EMAIL     TEXT,
  METRICS              TEXT,
  CLOSING_BALANCE      TEXT,
  CURRENT_AMOUNT       TEXT,
  DAY_30_AMOUNT        TEXT,
  DAY_60_AMOUNT        TEXT,
  DAY_90_AMOUNT        TEXT,
  DAY_120_AMOUNT       TEXT,
  DAY_150_AMOUNT       TEXT,
  DAY_180_AMOUNT       TEXT,
  DAY_210_PLUS_AMOUNT  TEXT,
  -- Control columns
  SOURCE_FILE_NAME     TEXT,
  LOAD_TS              TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);