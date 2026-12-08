-- ============================================================
-- Script : 02_stage_dlq_stg_amex.sql
-- Purpose: Create internal stage for monthly AMEX CSV files
-- Role   : DEV_PA_COE_FIN_RW
-- Depends: 01_file_format_dlq_ff_amex_csv.sql (DLQ_FF_AMEX_CSV)
-- ============================================================

-- Set session context
USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DELINQUENCY;

-- Never use OR REPLACE here: it would drop all uploaded files
CREATE STAGE IF NOT EXISTS DLQ_STG_AMEX
  FILE_FORMAT = DLQ_FF_AMEX_CSV
  DIRECTORY = (ENABLE = TRUE)
  COMMENT = 'Internal stage for monthly AMEX delinquency CSV files';