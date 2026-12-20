-- 1. Overall fraud investigation KPIs.
SELECT
    COUNT(*) AS total_cases,
    COUNT(*) FILTER (WHERE status = 'confirmed') AS confirmed_cases,
    COUNT(*) FILTER (WHERE status = 'suspected') AS suspected_cases,
    COUNT(*) FILTER (WHERE status = 'dismissed') AS dismissed_cases,
    COUNT(DISTINCT player_id) FILTER (WHERE status = 'confirmed')
        AS confirmed_fraud_players,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE status = 'confirmed')
        / NULLIF(COUNT(*) FILTER (WHERE status IN ('confirmed', 'dismissed')), 0),
        2
    ) AS confirmed_share_of_resolved_pct,
    COALESCE(SUM(financial_loss) FILTER (WHERE status = 'confirmed'), 0)
        AS confirmed_fraud_loss_eur,
    ROUND(AVG(financial_loss) FILTER (WHERE status = 'confirmed'), 2)
        AS avg_confirmed_case_loss_eur
FROM fraud_cases;


-- 2. Compare fraud categories by status, confirmed loss and share of loss.
WITH fraud_summary AS (
    SELECT
        fraud_type,
        COUNT(*) AS total_cases,
        COUNT(*) FILTER (WHERE status = 'confirmed') AS confirmed_cases,
        COUNT(*) FILTER (WHERE status = 'suspected') AS suspected_cases,
        COUNT(*) FILTER (WHERE status = 'dismissed') AS dismissed_cases,
        COALESCE(SUM(financial_loss) FILTER (WHERE status = 'confirmed'), 0)
            AS confirmed_loss_eur
    FROM fraud_cases
    GROUP BY fraud_type
)
SELECT
    *,
    ROUND(
        100.0 * confirmed_loss_eur / NULLIF(SUM(confirmed_loss_eur) OVER (), 0),
        2
    ) AS share_of_confirmed_loss_pct
FROM fraud_summary
ORDER BY confirmed_loss_eur DESC, fraud_type;


-- 3. Monthly detection trends (not the month a loss was realised).
SELECT
    DATE_TRUNC('month', detected_at AT TIME ZONE 'UTC')::date AS detection_month,
    COUNT(*) AS detected_cases,
    COUNT(*) FILTER (WHERE status = 'confirmed') AS confirmed_cases,
    COUNT(*) FILTER (WHERE status = 'suspected') AS suspected_cases,
    COUNT(*) FILTER (WHERE status = 'dismissed') AS dismissed_cases,
    COALESCE(SUM(financial_loss) FILTER (WHERE status = 'confirmed'), 0)
        AS confirmed_loss_for_detected_cases_eur
FROM fraud_cases
GROUP BY 1
ORDER BY detection_month;


-- 4. Shared-device clusters for manual review.
WITH confirmed_players AS (
    SELECT DISTINCT player_id
    FROM fraud_cases
    WHERE status = 'confirmed'
)
SELECT
    d.device_fingerprint,
    COUNT(DISTINCT d.player_id) AS linked_players,
    COUNT(DISTINCT cp.player_id) AS linked_confirmed_fraud_players,
    COUNT(DISTINCT d.player_id) - COUNT(DISTINCT cp.player_id)
        AS linked_players_without_confirmed_case
FROM player_devices d
LEFT JOIN confirmed_players cp ON cp.player_id = d.player_id
GROUP BY d.device_fingerprint
HAVING COUNT(DISTINCT d.player_id) > 1
ORDER BY linked_confirmed_fraud_players DESC, linked_players DESC,
         d.device_fingerprint;
