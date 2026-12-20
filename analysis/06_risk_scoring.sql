-- 1. Create a reusable one-row-per-player risk view for analytics/Power BI.
CREATE OR REPLACE VIEW vw_player_risk AS
WITH transaction_stats AS (
    SELECT
        player_id,
        COUNT(*) FILTER (WHERE status IN ('successful', 'declined'))
            AS decisioned_attempts,
        COUNT(*) FILTER (WHERE status = 'declined')
            AS declined_attempts
    FROM transactions
    GROUP BY player_id
),
chargeback_stats AS (
    SELECT
        t.player_id,
        COUNT(c.id) AS chargeback_count
    FROM chargebacks c
    JOIN transactions t ON t.id = c.transaction_id
    GROUP BY t.player_id
),
shared_devices AS (
    SELECT device_fingerprint
    FROM player_devices
    GROUP BY device_fingerprint
    HAVING COUNT(DISTINCT player_id) > 1
),
shared_device_players AS (
    SELECT DISTINCT d.player_id
    FROM player_devices d
    JOIN shared_devices s ON s.device_fingerprint = d.device_fingerprint
),
ranked_identity AS (
    SELECT
        player_id,
        status,
        ROW_NUMBER() OVER (
            PARTITION BY player_id
            ORDER BY submitted_at DESC, id DESC
        ) AS rn
    FROM kyc_checks
    WHERE check_type = 'identity'
),
features AS (
    SELECT
        p.id AS player_id,
        COALESCE(t.decisioned_attempts, 0) AS decisioned_attempts,
        COALESCE(t.declined_attempts, 0) AS declined_attempts,
        100.0 * COALESCE(t.declined_attempts, 0)
            / NULLIF(t.decisioned_attempts, 0) AS decline_rate_pct,
        COALESCE(c.chargeback_count, 0) AS chargeback_count,
        (s.player_id IS NOT NULL) AS has_shared_device,
        COALESCE(k.status, 'not_submitted') AS identity_status
    FROM players p
    LEFT JOIN transaction_stats t ON t.player_id = p.id
    LEFT JOIN chargeback_stats c ON c.player_id = p.id
    LEFT JOIN shared_device_players s ON s.player_id = p.id
    LEFT JOIN ranked_identity k ON k.player_id = p.id AND k.rn = 1
),
points AS (
    SELECT
        *,
        CASE WHEN chargeback_count > 0 THEN 40 ELSE 0 END
            AS chargeback_points,
        CASE WHEN has_shared_device THEN 35 ELSE 0 END
            AS shared_device_points,
        CASE WHEN decisioned_attempts >= 5
                   AND decline_rate_pct >= 30
             THEN 15 ELSE 0 END AS decline_points,
        CASE WHEN identity_status = 'rejected' THEN 10 ELSE 0 END
            AS identity_points
    FROM features
),
scores AS (
    SELECT
        *,
        chargeback_points + shared_device_points + decline_points
            + identity_points AS risk_score
    FROM points
)
SELECT
    player_id,
    decisioned_attempts,
    declined_attempts,
    ROUND(decline_rate_pct, 2) AS decline_rate_pct,
    chargeback_count,
    has_shared_device,
    identity_status,
    chargeback_points,
    shared_device_points,
    decline_points,
    identity_points,
    risk_score,
    CASE
        WHEN risk_score >= 50 THEN 'high'
        WHEN risk_score >= 20 THEN 'medium'
        ELSE 'low'
    END AS risk_level
FROM scores;


-- 2. Risk distribution: all players, not only those with transactions.
SELECT
    risk_level,
    COUNT(*) AS player_count,
    ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2)
        AS share_of_players_pct,
    ROUND(AVG(risk_score), 2) AS avg_risk_score
FROM vw_player_risk
GROUP BY risk_level
ORDER BY MIN(risk_score);


-- 3. Review queue: highest-scoring accounts, with a transparent breakdown.
SELECT *
FROM vw_player_risk
WHERE risk_level = 'high'
ORDER BY risk_score DESC, player_id
LIMIT 50;


-- 4. Retrospective overlap with confirmed fraud in the SAME dataset.
WITH confirmed_players AS (
    SELECT DISTINCT player_id
    FROM fraud_cases
    WHERE status = 'confirmed'
)
SELECT
    r.risk_level,
    COUNT(*) AS player_count,
    COUNT(c.player_id) AS players_with_confirmed_case,
    ROUND(
        100.0 * COUNT(c.player_id) / NULLIF(COUNT(*), 0), 2
    ) AS recorded_confirmed_case_share_pct
FROM vw_player_risk r
LEFT JOIN confirmed_players c ON c.player_id = r.player_id
GROUP BY r.risk_level
ORDER BY MIN(r.risk_score);