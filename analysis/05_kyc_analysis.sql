-- 1. KYC performance by check type.
SELECT
    check_type,
    COUNT(*) AS submitted_checks,
    COUNT(*) FILTER (WHERE status = 'approved') AS approved_checks,
    COUNT(*) FILTER (WHERE status = 'rejected') AS rejected_checks,
    COUNT(*) FILTER (WHERE status = 'pending') AS pending_checks,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE status = 'approved')
        / NULLIF(COUNT(*) FILTER (WHERE status IN ('approved', 'rejected')), 0),
        2
    ) AS approval_rate_pct,
    ROUND(
        AVG(EXTRACT(EPOCH FROM (completed_at - submitted_at)) / 3600)
            FILTER (WHERE status IN ('approved', 'rejected')),
        2
    ) AS avg_completed_check_hours
FROM kyc_checks
GROUP BY check_type
ORDER BY check_type;


-- 2. KYC rejection reasons and share within each check type.
WITH reasons AS (
    SELECT
        check_type, rejection_reason, COUNT(*) AS rejected_checks
    FROM kyc_checks
    WHERE status = 'rejected'
    GROUP BY check_type, rejection_reason
)
SELECT
    check_type,
    rejection_reason,
    rejected_checks,
    ROUND(
        100.0 * rejected_checks
        / NULLIF(SUM(rejected_checks) OVER (PARTITION BY check_type), 0),
        2
    ) AS share_of_rejections_pct
FROM reasons
ORDER BY check_type, rejected_checks DESC, rejection_reason;


-- 3. Player-level identity verification coverage.
-- Latest submitted identity check is used (not address or payment method).

WITH ranked_checks AS (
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
player_status AS (
    SELECT
        p.id AS player_id,
        COALESCE(k.status, 'not_submitted') AS identity_status
    FROM players p
    LEFT JOIN ranked_checks k ON k.player_id = p.id AND k.rn = 1
)
SELECT
    identity_status,
    COUNT(*) AS player_count,
    ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2)
        AS share_of_players_pct
FROM player_status
GROUP BY identity_status
ORDER BY player_count DESC, identity_status;
