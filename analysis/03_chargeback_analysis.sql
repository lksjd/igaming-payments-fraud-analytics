-- 1. Overall chargeback KPIs, for eligible deposits.
WITH eligible_deposits AS (
    SELECT t.id, t.amount
    FROM transactions t
    JOIN payment_providers pp ON pp.id = t.provider_id
    WHERE t.transaction_type = 'deposit'
      AND t.status = 'successful'
      AND pp.payment_method = 'card'
      AND t.created_at < TIMESTAMPTZ '2025-11-17 00:00:00+00'
)
SELECT
    COUNT(*) AS eligible_deposits,
    SUM(d.amount) AS eligible_deposit_volume_eur,
    COUNT(c.id) AS chargebacks,
    ROUND(100.0 * COUNT(c.id) / NULLIF(COUNT(*), 0), 2)
        AS chargeback_rate_pct,
    COALESCE(SUM(c.amount), 0) AS disputed_amount_eur,
    COUNT(c.id) FILTER (WHERE c.status = 'open') AS open_cases,
    COUNT(c.id) FILTER (WHERE c.status = 'won') AS won_cases,
    COUNT(c.id) FILTER (WHERE c.status = 'lost') AS lost_cases,
    COALESCE(SUM(c.amount) FILTER (WHERE c.status = 'lost'), 0)
        AS lost_amount_eur,
    COALESCE(SUM(c.amount) FILTER (WHERE c.status = 'open'), 0)
        AS open_disputed_amount_eur,
    ROUND(
        100.0 * COUNT(c.id) FILTER (WHERE c.status = 'won')
        / NULLIF(COUNT(c.id) FILTER (WHERE c.status IN ('won', 'lost')), 0),
        2
    ) AS win_rate_pct
FROM eligible_deposits d
LEFT JOIN chargebacks c ON c.transaction_id = d.id;


-- 2. Compare card providers, including providers with zero disputes.
SELECT
    pp.name AS provider_name,
    COUNT(*) AS eligible_deposits,
    COUNT(c.id) AS chargebacks,
    ROUND(100.0 * COUNT(c.id) / NULLIF(COUNT(*), 0), 2)
        AS chargeback_rate_pct,
    COALESCE(SUM(c.amount), 0) AS disputed_amount_eur,
    COALESCE(SUM(c.amount) FILTER (WHERE c.status = 'lost'), 0)
        AS lost_amount_eur,
    ROUND(
        100.0 * COUNT(c.id) FILTER (WHERE c.status = 'won')
        / NULLIF(COUNT(c.id) FILTER (WHERE c.status IN ('won', 'lost')), 0),
        2
    ) AS win_rate_pct
FROM transactions t
JOIN payment_providers pp ON pp.id = t.provider_id
LEFT JOIN chargebacks c ON c.transaction_id = t.id
WHERE t.transaction_type = 'deposit'
  AND t.status = 'successful'
  AND pp.payment_method = 'card'
  AND t.created_at < TIMESTAMPTZ '2025-11-17 00:00:00+00'
GROUP BY pp.id, pp.name
ORDER BY chargeback_rate_pct DESC NULLS LAST, provider_name;


-- 3. Chargeback reasons and case outcomes (all recorded disputes).
WITH reason_summary AS (
    SELECT
        reason,
        COUNT(*) AS chargebacks,
        COUNT(*) FILTER (WHERE status = 'lost') AS lost_cases,
        SUM(amount) AS disputed_amount_eur,
        COALESCE(SUM(amount) FILTER (WHERE status = 'lost'), 0)
            AS lost_amount_eur
    FROM chargebacks
    GROUP BY reason
)
SELECT
    *,
    ROUND(
        100.0 * chargebacks / NULLIF(SUM(chargebacks) OVER (), 0),
        2
    ) AS share_of_chargebacks_pct
FROM reason_summary
ORDER BY chargebacks DESC, reason;


-- 4. Monthly chargeback rates by ORIGINAL deposit month, not dispute month.
-- November is partial (only eligible deposits before Nov 17); December
-- is excluded.
SELECT
    DATE_TRUNC('month', t.created_at AT TIME ZONE 'UTC')::date AS deposit_month,
    COUNT(*) AS eligible_deposits,
    COUNT(c.id) AS chargebacks,
    ROUND(100.0 * COUNT(c.id) / NULLIF(COUNT(*), 0), 2)
        AS chargeback_rate_pct,
    COALESCE(SUM(c.amount) FILTER (WHERE c.status = 'lost'), 0)
        AS lost_amount_eur
FROM transactions t
JOIN payment_providers pp ON pp.id = t.provider_id
LEFT JOIN chargebacks c ON c.transaction_id = t.id
WHERE t.transaction_type = 'deposit'
  AND t.status = 'successful'
  AND pp.payment_method = 'card'
  AND t.created_at < TIMESTAMPTZ '2025-11-17 00:00:00+00'
GROUP BY 1
ORDER BY deposit_month;