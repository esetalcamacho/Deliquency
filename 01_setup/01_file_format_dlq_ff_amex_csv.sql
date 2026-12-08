-- ============================================================
-- Script : 01_file_format_dlq_ff_amex_csv.sql
-- Purpose: Create CSV file format for monthly AMEX files
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: None
-- ============================================================

-- Set session context
USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DELINQUENCY;

-- Safe to use OR REPLACE: a file format holds no data
CREATE OR REPLACE FILE FORMAT DLQ_FF_AMEX_CSV
  TYPE = CSV
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  TRIM_SPACE = TRUE
  EMPTY_FIELD_AS_NULL = TRUE
  NULL_IF = ('', 'NULL')
  ENCODING = 'UTF8'
  ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE;