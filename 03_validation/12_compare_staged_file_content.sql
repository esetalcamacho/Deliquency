USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Content fingerprint per file (order-independent hash of all lines, no PII)
SELECT
    METADATA$FILENAME              AS file_name,
    COUNT(*)                       AS total_lines,
    HASH_AGG($1)                   AS content_hash
FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
    (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_LINES',
     PATTERN     => '.*_v2[.]csv')
GROUP BY file_name
ORDER BY file_name;