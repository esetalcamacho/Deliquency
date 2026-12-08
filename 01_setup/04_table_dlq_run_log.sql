USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- One row per monthly load: row counts per layer and balance reconciliation
CREATE TABLE IF NOT EXISTS DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_RUN_LOG (
    run_id              NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    run_ts              TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    run_by              VARCHAR       DEFAULT CURRENT_USER(),
    source_file_name    VARCHAR,
    report_month        DATE,
    raw_rows            NUMBER,
    clean_rows          NUMBER,
    matched_rows        NUMBER,
    employee_rows       NUMBER,
    unassigned_rows     NUMBER,
    rejected_rows       NUMBER,
    total_balance       NUMBER(38,2),
    status              VARCHAR,      -- e.g. 'OK' or 'CHECK'
    notes               VARCHAR
);