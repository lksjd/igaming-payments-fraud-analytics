-- 1. Provider scorecard and approval rank, separately for deposits/withdrawals.
WITH provider_stats AS (
    SELECT
        pp.id AS provider_id,
        pp.name AS provider_name,
        pp.payment_method,
        t.transaction_type,
        COUNT(*) AS attempts,
        COUNT(*) FILTER (WHERE t.status = 'successful') AS successful,
        COUNT(*) FILTER (WHERE t.status = 'declined') AS declined,
        COALESCE(SUM(t.amount) FILTER (WHERE t.status = 'successful'), 0)
            AS successful_volume_eur,
        SUM(t.fee_amount) AS processing_fees_eur,
        AVG(t.processing_time_ms) FILTER (
            WHERE t.status IN ('successful', 'declined')
        ) AS avg_processing_time_ms
    FROM transactions t
    JOIN payment_providers pp ON pp.id = t.provider_id
    GROUP BY pp.id, pp.name, pp.payment_method, t.transaction_type
),
metrics AS (
    SELECT
        *,
        100.0 * successful / NULLIF(successful + declined, 0) AS approval_rate,
        100.0 * processing_fees_eur / NULLIF(successful_volume_eur, 0)
            AS effective_fee_pct
    FROM provider_stats
)
SELECT
    transaction_type,
    provider_name,
    payment_method,
    attempts,
    successful + declined AS decisioned_attempts,
    successful,
    declined,
    ROUND(approval_rate, 2) AS approval_rate_pct,
    CASE WHEN approval_rate IS NOT NULL THEN
        DENSE_RANK() OVER (
            PARTITION BY transaction_type ORDER BY approval_rate DESC NULLS LAST
        )
    END AS approval_rank,
    successful_volume_eur,
    processing_fees_eur,
    ROUND(effective_fee_pct, 2) AS effective_fee_pct,
    ROUND(avg_processing_time_ms, 0) AS avg_processing_time_ms
FROM metrics
ORDER BY transaction_type, approval_rank NULLS LAST, provider_name;


-- 2. Compare payment methods; use pooled counts, not averages of provider rates.
SELECT
    pp.payment_method,
    t.transaction_type,
    COUNT(*) AS attempts,
    COUNT(*) FILTER (WHERE t.status = 'successful') AS successful,
    COUNT(*) FILTER (WHERE t.status = 'declined') AS declined,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE t.status = 'successful')
        / NULLIF(COUNT(*) FILTER (
            WHERE t.status IN ('successful', 'declined')
        ), 0),
        2
    ) AS approval_rate_pct,
    COALESCE(SUM(t.amount) FILTER (WHERE t.status = 'successful'), 0)
        AS successful_volume_eur,
    SUM(t.fee_amount) AS processing_fees_eur
FROM transactions t
JOIN payment_providers pp ON pp.id = t.provider_id
GROUP BY pp.payment_method, t.transaction_type
ORDER BY t.transaction_type, approval_rate_pct DESC NULLS LAST;


-- 3. Provider decline breakdown for deposits.
WITH provider_totals AS (
    SELECT
        provider_id,
        COUNT(*) FILTER (WHERE status IN ('successful', 'declined'))
            AS decisioned_attempts,
        COUNT(*) FILTER (WHERE status = 'declined') AS total_declines
    FROM transactions
    WHERE transaction_type = 'deposit'
    GROUP BY provider_id
),
decline_reasons AS (
    SELECT
        provider_id,
        decline_reason,
        COUNT(*) AS decline_count
    FROM transactions
    WHERE transaction_type = 'deposit' AND status = 'declined'
    GROUP BY provider_id, decline_reason
)
SELECT
    pp.name AS provider_name,
    dr.decline_reason,
    dr.decline_count,
    pt.decisioned_attempts,
    pt.total_declines,
    ROUND(
        100.0 * dr.decline_count / NULLIF(pt.total_declines, 0), 2
    ) AS share_of_provider_declines_pct,
    ROUND(
        100.0 * dr.decline_count / NULLIF(pt.decisioned_attempts, 0), 2
    ) AS reason_rate_pct
FROM decline_reasons dr
JOIN provider_totals pt ON pt.provider_id = dr.provider_id
JOIN payment_providers pp ON pp.id = dr.provider_id
ORDER BY pp.name, dr.decline_count DESC, dr.decline_reason;