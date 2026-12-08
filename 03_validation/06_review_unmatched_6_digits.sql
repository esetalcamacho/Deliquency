USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Detail of top-balance UNMATCHED rows with a normal 6-digit employee ID
SELECT
    amex_id,
    amex_email,
    SPLIT_PART(amex_email, '@', 2)  AS email_domain,
    CARD_REGION,
    CARDMEMBER_STATUS,
    CLOSING_BALANCE,
    CURRENT_AMOUNT,
    DAY_30_AMOUNT,
    DAY_60_AMOUNT,
    DAY_90_AMOUNT,
    DAY_120_AMOUNT,
    DAY_210_PLUS_AMOUNT
FROM DLQ_MATCHED_AMEX
WHERE reject_reason = 'UNMATCHED'
  AND amex_id RLIKE '^[0-9]{6}$'
ORDER BY CLOSING_BALANCE DESC
LIMIT 25;

USE ROLE DEV_PA_COE_FIN_RW;
USE SECONDARY ROLES ALL;
USE WAREHOUSE AGENT_WH;
USE SCHEMA DEV_PA_COE_FIN_DB.DELINQUENCY;

-- Size UNMATCHED rows by card status and aging (aggregates only)
SELECT
    CARDMEMBER_STATUS,
    COUNT(*)                                                        AS row_count,
    SUM(CLOSING_BALANCE)                                            AS total_balance,
    SUM(CURRENT_AMOUNT + DAY_30_AMOUNT)                             AS balance_0_30,
    SUM(DAY_60_AMOUNT + DAY_90_AMOUNT + DAY_120_AMOUNT
        + DAY_150_AMOUNT + DAY_180_AMOUNT + DAY_210_PLUS_AMOUNT)    AS balance_60_plus
FROM DLQ_MATCHED_AMEX
WHERE reject_reason = 'UNMATCHED'
GROUP BY CARDMEMBER_STATUS
ORDER BY total_balance DESC;