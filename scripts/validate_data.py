import os

import psycopg
from dotenv import load_dotenv
from psycopg import sql


EXPECTED_COUNTS = {
    "players": 10_000,
    "payment_providers": 6,
    "transactions": 100_000,
    "kyc_checks": 15_000,
    "player_devices": 12_000,
    "chargebacks": 800,
    "fraud_cases": 500,
    "experiments": 1,
    "experiment_results": 4000,
}

CHECKS = {
    "Payments before registration": """
        SELECT COUNT(*)
        FROM transactions t JOIN players p ON p.id = t.player_id
        WHERE t.created_at < p.registered_at
    """,
    "KYC checks before registration": """
        SELECT COUNT(*)
        FROM kyc_checks k JOIN players p ON p.id = k.player_id
        WHERE k.submitted_at < p.registered_at
    """,
    "Devices before registration": """
        SELECT COUNT(*)
        FROM player_devices d JOIN players p ON p.id = d.player_id
        WHERE d.first_seen_at < p.registered_at
    """,
    "Fraud cases before registration": """
        SELECT COUNT(*)
        FROM fraud_cases f JOIN players p ON p.id = f.player_id
        WHERE f.detected_at < p.registered_at
    """,
    "Invalid chargebacks": """
        SELECT COUNT(*)
        FROM chargebacks c
        JOIN transactions t ON t.id = c.transaction_id
        JOIN payment_providers pp ON pp.id = t.provider_id
        WHERE t.status <> 'successful'
           OR t.transaction_type <> 'deposit'
           OR pp.payment_method <> 'card'
           OR c.amount > t.amount
           OR c.opened_at < t.created_at
    """,
    "Invalid experiment results": """
        SELECT COUNT(*)
        FROM experiment_results er
        JOIN transactions t ON t.id = er.transaction_id
        JOIN experiments e ON e.id = er.experiment_id
        WHERE er.player_id <> t.player_id
           OR er.assigned_at < e.started_at
           OR er.assigned_at >= e.ended_at
           OR t.created_at < er.assigned_at
           OR t.created_at >= e.ended_at
           OR t.transaction_type <> 'deposit'
           OR t.status NOT IN ('successful', 'declined')
    """,
    "Unbalanced experiment variants": """
        SELECT COUNT(*)
        FROM (
            SELECT e.id
            FROM experiments e
            LEFT JOIN experiment_results er ON er.experiment_id = e.id
            GROUP BY e.id
            HAVING COUNT(*) FILTER (WHERE er.variant = 'A') <> 2000
                OR COUNT(*) FILTER (WHERE er.variant = 'B') <> 2000
        ) invalid
    """,
    "Incorrect payment fees": """
        SELECT COUNT(*)
        FROM transactions t
        JOIN payment_providers pp ON pp.id = t.provider_id
        WHERE t.fee_amount <> CASE
            WHEN t.status = 'successful'
            THEN ROUND(t.amount * pp.fee_percentage / 100, 2)
            ELSE 0
        END
    """,
}


def main():
    load_dotenv()
    failures = 0

    with psycopg.connect(
        host=os.environ["DB_HOST"], port=os.environ["DB_PORT"],
        dbname=os.environ["DB_NAME"], user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
    ) as connection:
        with connection.cursor() as cursor:
            print("Row counts:")
            for table, expected in EXPECTED_COUNTS.items():
                cursor.execute(sql.SQL("SELECT COUNT(*) FROM {}").format(sql.Identifier(table)))
                actual = cursor.fetchone()[0]
                passed = actual == expected
                failures += not passed
                print(f"{'PASS' if passed else 'FAIL'} {table}: {actual:,} / {expected:,}")

            print("\nBusiness rules:")
            for name, query in CHECKS.items():
                cursor.execute(query)
                invalid = cursor.fetchone()[0]
                passed = invalid == 0
                failures += not passed
                print(f"{'PASS' if passed else 'FAIL'} {name}: {invalid:,} violations")

    if failures:
        raise SystemExit(f"Validation failed: {failures} checks.")
    print("\nAll validation checks passed.")


if __name__ == "__main__":
    main()
