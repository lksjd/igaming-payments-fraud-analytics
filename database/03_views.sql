--Power BI reporting views (PostgreSQL).
CREATE OR REPLACE VIEW vw_bi_payments AS
SELECT
    t.id AS transaction_id,
    t.player_id,
    t.provider_id,
    (t.created_at AT TIME ZONE 'UTC')::date AS payment_date,
    t.transaction_type,
    t.amount,
    t.status AS payment_status,
    t.decline_reason,
    t.processing_time_ms,
    t.fee_amount,
    c.id AS chargeback_id,
    c.status AS chargeback_status,
    c.reason AS chargeback_reason,
    c.amount AS chargeback_amount,
    (
        t.transaction_type = 'deposit'
        AND t.status = 'successful'
        AND pp.payment_method = 'card'
        AND t.created_at < TIMESTAMPTZ '2025-11-17 00:00:00+00'
    ) AS is_chargeback_eligible,
    er.experiment_id,
    e.name AS experiment_name,
    er.variant AS experiment_variant
FROM transactions t
JOIN payment_providers pp ON pp.id = t.provider_id
LEFT JOIN chargebacks c ON c.transaction_id = t.id
LEFT JOIN experiment_results er ON er.transaction_id = t.id
LEFT JOIN experiments e ON e.id = er.experiment_id;


CREATE OR REPLACE VIEW vw_bi_kyc AS
SELECT
    id AS check_id,
    player_id,
    (submitted_at AT TIME ZONE 'UTC')::date AS submission_date,
    check_type,
    status AS check_status,
    rejection_reason,
    EXTRACT(EPOCH FROM (completed_at - submitted_at)) / 3600
        AS completed_check_hours
FROM kyc_checks;


CREATE OR REPLACE VIEW vw_bi_fraud AS
SELECT
    id AS fraud_case_id,
    player_id,
    (detected_at AT TIME ZONE 'UTC')::date AS detection_date,
    fraud_type,
    status AS case_status,
    financial_loss
FROM fraud_cases;


CREATE OR REPLACE VIEW vw_bi_players AS
SELECT
    p.id AS player_id,
    p.country,
    p.account_status,
    r.identity_status,
    r.decisioned_attempts,
    r.declined_attempts,
    r.decline_rate_pct,
    r.chargeback_count,
    r.has_shared_device,
    r.chargeback_points,
    r.shared_device_points,
    r.decline_points,
    r.identity_points,
    r.risk_score,
    r.risk_level,
    CASE r.risk_level WHEN 'low' THEN 1 WHEN 'medium' THEN 2
                      WHEN 'high' THEN 3 END AS risk_sort_order
FROM players p
JOIN vw_player_risk r ON r.player_id = p.id;

-- Validation: row count must equal distinct key count for each view.
SELECT 'FactPayments' AS model_table, COUNT(*) AS row_count,
       COUNT(DISTINCT transaction_id) AS distinct_keys
FROM vw_bi_payments
UNION ALL
SELECT 'FactKYC', COUNT(*), COUNT(DISTINCT check_id) FROM vw_bi_kyc
UNION ALL
SELECT 'FactFraud', COUNT(*), COUNT(DISTINCT fraud_case_id) FROM vw_bi_fraud
UNION ALL
SELECT 'DimPlayers', COUNT(*), COUNT(DISTINCT player_id) FROM vw_bi_players
UNION ALL
SELECT 'DimProviders', COUNT(*), COUNT(DISTINCT id) FROM payment_providers;