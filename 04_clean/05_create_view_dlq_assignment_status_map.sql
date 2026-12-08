USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Translation view: technical ASSIGNMENT_STATUS values -> business labels.
-- 2026-12-03 created.
--   * One row per ASSIGNMENT_STATUS value in DLQ_MATCHED_AMEX.
--   * Joined 1:* to DLQ_MATCHED_AMEX by ASSIGNMENT_STATUS in Power BI.
--   * Technical values are unchanged, so existing measures keep working.
CREATE OR REPLACE VIEW DLQ_ASSIGNMENT_STATUS_MAP (
    ASSIGNMENT_STATUS,
    ASSIGNMENT_LABEL,
    ASSIGNMENT_SORT
)
COPY GRANTS
AS
SELECT
    CAST(t.status AS VARCHAR) AS assignment_status,
    CAST(t.label  AS VARCHAR) AS assignment_label,
    CAST(t.sort   AS INT)     AS assignment_sort
FROM VALUES
    ('EMPLOYEE',             'Assigned',                    1),
    ('NO_HR_ACTIVE_CARD',    'Unassigned - active card',    2),
    ('NO_HR_CANCELLED_CARD', 'Unassigned - cancelled card', 3),
    ('NO_HR_OTHER',          'Unassigned - other',          4)
    AS t (status, label, sort);

-- Verify 1: the view has 4 rows in the right order
SELECT * FROM DLQ_ASSIGNMENT_STATUS_MAP ORDER BY ASSIGNMENT_SORT;

-- Verify 2: every status in MATCHED has a label (aggregates only)
SELECT
    m.ASSIGNMENT_STATUS,
    COUNT(*)                          AS row_count,
    COUNT_IF(a.ASSIGNMENT_LABEL IS NULL) AS rows_without_label
FROM DLQ_MATCHED_AMEX m
LEFT JOIN DLQ_ASSIGNMENT_STATUS_MAP a
       ON a.ASSIGNMENT_STATUS = m.ASSIGNMENT_STATUS
GROUP BY m.ASSIGNMENT_STATUS
ORDER BY m.ASSIGNMENT_STATUS;