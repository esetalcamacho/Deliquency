USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Lookup: plain-language meaning and required action for each KEY_QUALITY_FLAG
-- 2026-11-26: created for the Data Quality page (one row per flag)
CREATE OR REPLACE VIEW DLQ_KEY_QUALITY_MAP
COPY GRANTS
AS
SELECT *
FROM VALUES
    ('OK',                      'AMEX and HR match',                                  'No action',                     '1. Complete',             1, 1),
    ('EMAIL_FILLED_FROM_HR',    'Email missing in AMEX - taken from HR',              'Add email in AMEX',             '2. Fix in AMEX',          2, 2),
    ('NON_CORP_EMAIL_REPLACED', 'Personal email in AMEX - replaced by HR email',      'Update email in AMEX',          '2. Fix in AMEX',          2, 3),
    ('ID_FILLED_FROM_HR',       'Employee ID missing in AMEX - found by email',       'Add employee ID in AMEX',       '2. Fix in AMEX',          2, 4),
    ('AMEX_ID_NOT_IN_HR',       'AMEX employee ID not in HR - found by email',        'Correct employee ID in AMEX',   '2. Fix in AMEX',          2, 5),
    ('EMAIL_DIFFERS_FROM_HR',   'Both emails are corporate but different',            'Confirm the correct email',     '3. Review',               3, 6),
    ('NOT_RESOLVED',            'No card owner found in HR',                          'Identify the card owner',       '4. No owner',             4, 7)
AS t (KEY_QUALITY_FLAG, WHAT_HAPPENED, REQUIRED_ACTION, IMPACT_GROUP, IMPACT_SORT, FLAG_SORT);

-- Verify: every flag in MATCHED must exist in the map (expected: 0 rows)
SELECT DISTINCT m.key_quality_flag
FROM DLQ_MATCHED_AMEX m
LEFT JOIN DLQ_KEY_QUALITY_MAP k
    ON k.key_quality_flag = m.key_quality_flag
WHERE k.key_quality_flag IS NULL;