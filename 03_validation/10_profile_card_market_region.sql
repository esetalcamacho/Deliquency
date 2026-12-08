USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Query 1: Region -> Market hierarchy (which markets compose each region)
SELECT
    card_region,
    card_market,
    COUNT(*)                                          AS card_count,
    SUM(closing_balance)                              AS total_balance,
    SUM(day_30_amount + day_60_amount + day_90_amount + day_120_amount
        + day_150_amount + day_180_amount + day_210_plus_amount) AS past_due_balance
FROM DLQ_MATCHED_AMEX
WHERE report_month = '2026-11-01'
GROUP BY card_region, card_market
ORDER BY card_region, total_balance DESC;

-- Query 2: Hierarchy check - a market should belong to exactly one region
-- (any row returned = market appears under more than one region)
SELECT
    card_market,
    COUNT(DISTINCT card_region)               AS region_count,
    LISTAGG(DISTINCT card_region, ' | ')      AS regions
FROM DLQ_MATCHED_AMEX
WHERE report_month = '2026-11-01'
GROUP BY card_market
HAVING COUNT(DISTINCT card_region) > 1;

-- Query 3: Account type and cardmember status distribution
SELECT
    account_type,
    cardmember_status,
    COUNT(*)             AS card_count,
    SUM(closing_balance) AS total_balance
FROM DLQ_MATCHED_AMEX
WHERE report_month = '2026-11-01'
GROUP BY account_type, cardmember_status
ORDER BY account_type, cardmember_status;

