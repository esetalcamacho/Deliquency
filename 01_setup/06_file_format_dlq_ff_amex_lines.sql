USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Line-level file format: reads each physical line as a single column
-- Used only for pre-load inspection (Bill Date + header position)
-- REPLACE_INVALID_CHARACTERS: AMEX files may contain non-UTF8 bytes (e.g. accented names);
-- replaced here because this format is for inspection only, not for the real load
CREATE FILE FORMAT IF NOT EXISTS DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_LINES
    TYPE                       = CSV
    FIELD_DELIMITER            = NONE
    RECORD_DELIMITER           = '\n'
    SKIP_HEADER                = 0
    ENCODING                   = 'UTF8'
    REPLACE_INVALID_CHARACTERS = TRUE
    COMMENT                    = 'Line-level reader for AMEX file preamble inspection';

-- Ensure the setting also applies if the format already existed (idempotent)
ALTER FILE FORMAT DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_LINES
    SET REPLACE_INVALID_CHARACTERS = TRUE;

-- Verify creation and owner role
SHOW FILE FORMATS LIKE 'DLQ_FF_AMEX_LINES' IN SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Verify the option is active (look for REPLACE_INVALID_CHARACTERS = true)
DESC FILE FORMAT DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_LINES;