-- 1. Variant performance and outcome completeness.
SELECT
    e.id AS experiment_id,
    e.name AS experiment_name,
    er.variant,
    COUNT(*) AS participants,
    COUNT(*) FILTER (WHERE t.status = 'successful') AS successful_deposits,
    COUNT(*) FILTER (WHERE t.status = 'declined') AS declined_deposits,
    COUNT(*) FILTER (WHERE t.status IN ('pending', 'cancelled'))
        AS other_outcomes,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE t.status = 'successful')
        / NULLIF(COUNT(*), 0),
        2
    ) AS success_rate_pct
FROM experiment_results er
JOIN experiments e ON e.id = er.experiment_id
JOIN transactions t ON t.id = er.transaction_id
GROUP BY e.id, e.name, er.variant
ORDER BY e.id, er.variant;


-- 2. Compare A vs B: absolute and relative lift, two-proportion z-test,
-- and approximate 95% confidence interval for the absolute difference.
WITH counts AS (
    SELECT
        er.experiment_id,
        COUNT(*) FILTER (WHERE er.variant = 'A') AS n_a,
        COUNT(*) FILTER (WHERE er.variant = 'B') AS n_b,
        COUNT(*) FILTER (
            WHERE er.variant = 'A' AND t.status = 'successful'
        ) AS successes_a,
        COUNT(*) FILTER (
            WHERE er.variant = 'B' AND t.status = 'successful'
        ) AS successes_b
    FROM experiment_results er
    JOIN transactions t ON t.id = er.transaction_id
    GROUP BY er.experiment_id
),
rates AS (
    SELECT
        *,
        1.0 * successes_a / NULLIF(n_a, 0) AS p_a,
        1.0 * successes_b / NULLIF(n_b, 0) AS p_b,
        1.0 * (successes_a + successes_b) / NULLIF(n_a + n_b, 0)
            AS p_pooled
    FROM counts
),
standard_errors AS (
    SELECT
        *,
        p_b - p_a AS absolute_lift,
        SQRT(
            p_pooled * (1 - p_pooled)
            * (1.0 / NULLIF(n_a, 0) + 1.0 / NULLIF(n_b, 0))
        ) AS pooled_se,
        SQRT(
            p_a * (1 - p_a) / NULLIF(n_a, 0)
            + p_b * (1 - p_b) / NULLIF(n_b, 0)
        ) AS unpooled_se,
        -- Require at least 5 observed successes and failures per group,
        -- and at least 5 expected under the null hypothesis.
        (
            successes_a >= 5 AND n_a - successes_a >= 5
            AND successes_b >= 5 AND n_b - successes_b >= 5
            AND n_a * p_pooled >= 5 AND n_a * (1 - p_pooled) >= 5
            AND n_b * p_pooled >= 5 AND n_b * (1 - p_pooled) >= 5
        ) AS normal_approx_ok
    FROM rates
),
test_results AS (
    SELECT
        *,
        CASE WHEN normal_approx_ok
             THEN absolute_lift / NULLIF(pooled_se, 0)
        END AS z_score
    FROM standard_errors
)
SELECT
    experiment_id,
    n_a AS participants_a,
    n_b AS participants_b,
    successes_a,
    successes_b,
    ROUND(100 * p_a, 2) AS success_rate_a_pct,
    ROUND(100 * p_b, 2) AS success_rate_b_pct,
    ROUND(100 * absolute_lift, 2) AS absolute_lift_pp,
    ROUND(100 * absolute_lift / NULLIF(p_a, 0), 2)
        AS relative_lift_pct,
    CASE WHEN normal_approx_ok THEN
        ROUND(100 * (absolute_lift - 1.959963984540054 * unpooled_se), 2)
    END AS ci_95_lower_pp,
    CASE WHEN normal_approx_ok THEN
        ROUND(100 * (absolute_lift + 1.959963984540054 * unpooled_se), 2)
    END AS ci_95_upper_pp,
    ROUND(z_score, 4) AS z_score,
    CASE
        WHEN z_score IS NULL THEN 'normal approximation not applicable'
        WHEN ABS(z_score) >= 1.959963984540054 THEN 'statistically significant'
        ELSE 'not statistically significant'
    END AS test_result
FROM test_results
ORDER BY experiment_id;


-- 3. Check payment-provider distribution between variants.
WITH provider_counts AS (
    SELECT
        er.experiment_id,
        er.variant,
        pp.name AS provider_name,
        COUNT(*) AS participant_count
    FROM experiment_results er
    JOIN transactions t ON t.id = er.transaction_id
    JOIN payment_providers pp ON pp.id = t.provider_id
    GROUP BY er.experiment_id, er.variant, pp.name
)
SELECT
    experiment_id,
    variant,
    provider_name,
    participant_count,
    ROUND(
        100.0 * participant_count
        / NULLIF(SUM(participant_count) OVER (
            PARTITION BY experiment_id, variant
        ), 0),
        2
    ) AS share_of_variant_pct
FROM provider_counts
ORDER BY experiment_id, provider_name, variant;
