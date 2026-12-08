USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE DATABASE DEV_PA_COE_FIN_DB;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Pre-load validation: one row per staged file (no PII)
-- Finds Bill Date anywhere in the preamble (report name lines are tolerated)
WITH lines AS (
    SELECT
        METADATA$FILENAME        AS file_name,
        METADATA$FILE_ROW_NUMBER AS line_no,
        $1                       AS line_text
    FROM @DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_STG_AMEX
        (FILE_FORMAT => 'DEV_PA_COE_FIN_DB.DELINQUENCY.DLQ_FF_AMEX_LINES',
         PATTERN     => '.*AMEX_Delinquency_[0-9]{4}-[0-9]{2}[.]csv')
),
per_file AS (
    SELECT
        file_name,
        -- Bill Date lines and parsed end date of the cycle
        COUNT_IF(line_text ILIKE '%Bill Date%Between%')                     AS bill_date_lines,
        MAX(IFF(line_text ILIKE '%Bill Date%Between%',
                REGEXP_SUBSTR(line_text,
                    'Between\\s+([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})\\s+and\\s+([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})',
                    1, 1, 'ie', 1), NULL))                                  AS bill_date_start_txt,
        MAX(IFF(line_text ILIKE '%Bill Date%Between%',
                REGEXP_SUBSTR(line_text,
                    'Between\\s+([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})\\s+and\\s+([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})',
                    1, 1, 'ie', 2), NULL))                                  AS bill_date_end_txt,
        -- Header line position (first column title)
        MIN(IFF(line_text ILIKE '%Cardmember Acct. No.%', line_no, NULL))  AS header_line_no,
        COUNT(*)                                                            AS total_lines
    FROM lines
    GROUP BY file_name
),
checks AS (
    SELECT
        file_name,
        bill_date_lines,
        TRY_TO_DATE(bill_date_start_txt, 'MM/DD/YYYY')                      AS bill_date_start,
        TRY_TO_DATE(bill_date_end_txt,   'MM/DD/YYYY')                      AS bill_date_end,
        DATE_TRUNC('MONTH', TRY_TO_DATE(bill_date_end_txt, 'MM/DD/YYYY'))   AS report_month_from_bill_date,
        TRY_TO_DATE(REGEXP_SUBSTR(file_name, 'AMEX_Delinquency_([0-9]{4}-[0-9]{2})[.]csv', 1, 1, 'e', 1) || '-01',
                    'YYYY-MM-DD')                                           AS report_month_from_filename,
        header_line_no,
        total_lines
    FROM per_file
)
SELECT
    file_name,
    bill_date_start,
    bill_date_end,
    report_month_from_bill_date,
    report_month_from_filename,
    header_line_no,
    total_lines,
    CASE
        WHEN bill_date_lines = 0                    THEN 'MISSING_BILL_DATE'
        WHEN bill_date_lines > 1                    THEN 'MULTIPLE_BILL_DATE'
        WHEN bill_date_end IS NULL                  THEN 'INVALID_BILL_DATE'
        WHEN header_line_no IS NULL                 THEN 'HEADER_NOT_FOUND'
        WHEN report_month_from_filename IS NULL
          OR report_month_from_filename <> report_month_from_bill_date
                                                    THEN 'FILENAME_MISMATCH'
        ELSE 'OK'
    END AS validation_status
FROM checks
ORDER BY file_name;