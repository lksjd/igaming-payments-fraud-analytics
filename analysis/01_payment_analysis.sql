-- 1. Overall payment KPIs
SELECT
    COUNT(*) AS total_attempts,
    COUNT(*) FILTER (WHERE status = 'successful') AS successful_transactions,
    COUNT(*) FILTER (WHERE status = 'declined') AS declined_transactions,
    COUNT(*) FILTER (WHERE status = 'pending') AS pending_transactions,
    COUNT(*) FILTER (WHERE status = 'cancelled') AS cancelled_transactions, ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'successful') / NULLIF(COUNT(*) FILTER (WHERE status IN ('successful', 'declined')), 0),2) AS approval_rate_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'successful') / NULLIF(COUNT(*), 0), 2) AS attempt_success_rate_pct,
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'deposit' AND status = 'successful'), 0) AS deposit_volume_eur,
    COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'withdrawal' AND status = 'successful'), 0) AS withdrawal_volume_eur,
    COALESCE(SUM(fee_amount), 0) AS processing_fees_eur
FROM transactions;

-- 2. Compare deposits and withdrawals.
SELECT
    transaction_type,
    COUNT(*) AS attempts,
    COUNT(*) FILTER (WHERE status = 'successful') AS successful,
    COUNT(*) FILTER (WHERE status = 'declined') AS declined,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status = 'successful') / NULLIF(COUNT(*) FILTER (WHERE status IN ('successful', 'declined')), 0),2) AS approval_rate_pct,
    COALESCE(SUM(amount) FILTER (WHERE status = 'successful'), 0) AS successful_volume_eur,
    ROUND(AVG(amount) FILTER (WHERE status = 'successful'), 2) AS avg_successful_amount_eur,
    ROUND(AVG(processing_time_ms) FILTER (WHERE status IN ('successful', 'declined')), 0) AS avg_processing_time_ms
FROM transactions
GROUP BY transaction_type
ORDER BY transaction_type;


-- 3. Monthly payment trends and month-over-month approval rate change.
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', created_at AT TIME ZONE 'UTC')::date AS month,
        transaction_type,
        COUNT(*) AS attempts,
        COUNT(*) FILTER (WHERE status = 'successful') AS successful,
        COUNT(*) FILTER (WHERE status = 'declined') AS declined,
        COALESCE(SUM(amount) FILTER (WHERE status = 'successful'), 0) AS successful_volume_eur
    FROM transactions
    GROUP BY 1, 2
),
rates AS (
    SELECT
        *,
        100.0 * successful / NULLIF(successful + declined, 0) AS approval_rate
    FROM monthly
)
SELECT
    month,
    transaction_type,
    attempts,
    successful,
    declined,
    successful_volume_eur,
    ROUND(approval_rate, 2) AS approval_rate_pct,
    ROUND(approval_rate - LAG(approval_rate) OVER (PARTITION BY transaction_type ORDER BY month), 2) AS mom_change_pp
FROM rates
ORDER BY transaction_type, month;


-- 4. Decline reasons: share of all declined attempts within each type.
WITH reasons AS (
    SELECT
        transaction_type,
        decline_reason,
        COUNT(*) AS declined_count,
        SUM(amount) AS declined_attempt_amount_eur
    FROM transactions
    WHERE status = 'declined'
    GROUP BY transaction_type, decline_reason
)
SELECT
    transaction_type,
    decline_reason,
    declined_count,
    declined_attempt_amount_eur,
    ROUND(
        100.0 * declined_count
        / NULLIF(SUM(declined_count) OVER (PARTITION BY transaction_type), 0),
        2
    ) AS share_of_declines_pct
FROM reasons
ORDER BY transaction_type, declined_count DESC, decline_reason;


-- 5. Deposit performance by player country.
-- Country is the player's registered country, not the transaction location.
SELECT
    p.country,
    COUNT(*) AS deposit_attempts,
    COUNT(*) FILTER (WHERE t.status = 'successful') AS successful_deposits,
    COUNT(*) FILTER (WHERE t.status = 'declined') AS declined_deposits,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE t.status = 'successful')
        / NULLIF(COUNT(*) FILTER (
            WHERE t.status IN ('successful', 'declined')
        ), 0),
        2
    ) AS approval_rate_pct,
    COALESCE(SUM(t.amount) FILTER (WHERE t.status = 'successful'), 0)
        AS deposit_volume_eur
FROM transactions t
JOIN players p ON p.id = t.player_id
WHERE t.transaction_type = 'deposit'
GROUP BY p.country
ORDER BY deposit_attempts DESC, p.country;