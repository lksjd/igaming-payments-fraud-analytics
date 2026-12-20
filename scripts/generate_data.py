import argparse
import os
import random
from datetime import datetime, timedelta, timezone
from decimal import Decimal, ROUND_HALF_UP

START = datetime(2025, 1, 1, tzinfo=timezone.utc)
END = datetime(2026, 1, 1, tzinfo=timezone.utc)
SEED = 42

# Fictional payment providers: name, method, fee %, active
PROVIDERS = [
    ("CardFlow", "card", Decimal("2.10"), True),
    ("CardBridge", "card", Decimal("2.50"), True),
    ("WalletOne", "e_wallet", Decimal("1.80"), True),
    ("WalletLink", "e_wallet", Decimal("1.50"), True),
    ("BankDirect", "bank_transfer", Decimal("0.90"), True),
    ("InstantBank", "bank_transfer", Decimal("1.20"), True),
]
APPROVAL_RATES = [0.83, 0.72, 0.91, 0.89, 0.86, 0.94]
TABLES = {
    "players": "country, registered_at, account_status",
    "payment_providers": "name, payment_method, fee_percentage, is_active",
    "transactions": "player_id, provider_id, transaction_type, amount, currency, status, decline_reason, processing_time_ms, fee_amount, created_at",
    "kyc_checks": "player_id, check_type, status, rejection_reason, submitted_at, completed_at",
    "player_devices": "player_id, device_fingerprint, ip_address, first_seen_at, last_seen_at",
    "chargebacks": "transaction_id, amount, reason, status, opened_at, resolved_at",
    "fraud_cases": "player_id, fraud_type, status, financial_loss, detected_at, resolved_at",
    "experiments": "name, description, started_at, ended_at",
    "experiment_results": "experiment_id, player_id, transaction_id, variant, assigned_at",
}


def random_time(rng, start, end):
    return start + timedelta(seconds=rng.randrange(int((end - start).total_seconds()) + 1))


def money(value):
    return Decimal(str(value)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def generate():
    rng = random.Random(SEED)
    data = {table: [] for table in TABLES}
    data["payment_providers"] = list(PROVIDERS)
    risk_players = set(rng.sample(range(1, 10_001), 650))

    for player_id in range(1, 10_001):
        registered = random_time(rng, START, datetime(2025, 9, 1, tzinfo=timezone.utc))
        status = rng.choices(["active", "restricted", "closed"], [75, 20, 5] if player_id in risk_players else [96, 3, 1])[0]
        country = rng.choices(["GB", "DE", "ES", "CA", "IE", "FI", "SE"], [24, 20, 15, 15, 10, 8, 8])[0]
        data["players"].append((country, registered, status))

    def registration(player_id):
        return data["players"][player_id - 1][1]

    def make_transaction(player_id, provider, created, kind, variant=None):
        risky = player_id in risk_players
        amount = money(min(2000, max(5, rng.lognormvariate(3.9 if kind == "deposit" else 4.5, 0.85))))
        probability = APPROVAL_RATES[provider - 1] - (0.12 if risky else 0)
        if variant == "B":
            probability += 0.045
        if variant is None and rng.random() < 0.025:
            status = rng.choice(["pending", "cancelled"])
        else:
            status = "successful" if rng.random() < min(0.98, probability) else "declined"
        reason = None
        if status == "declined":
            reasons = ["insufficient_funds", "issuer_declined", "provider_timeout", "verification_required"]
            weights = [36, 34, 20, 10] if not risky else [20, 25, 10, 45]
            reason = rng.choices(reasons, weights)[0]
        processing_time = None if status == "pending" else rng.randint(200, 2200) + (1000 if provider == 2 else 0)
        fee = money(amount * PROVIDERS[provider - 1][2] / 100) if status == "successful" else Decimal("0.00")
        data["transactions"].append((player_id, provider, kind, amount, "EUR", status, reason, processing_time, fee, created))
        return len(data["transactions"])

    experiment_start = datetime(2025, 10, 1, tzinfo=timezone.utc)
    experiment_end = datetime(2025, 11, 1, tzinfo=timezone.utc)
    data["experiments"].append(("Deposit authorisation test", "Simulated comparison of two payment strategies.", experiment_start, experiment_end))
    participants = rng.sample(range(1, 10_001), 4000)
    for i, player_id in enumerate(participants):
        variant = "A" if i < 2000 else "B"
        assigned = random_time(rng, experiment_start, experiment_end - timedelta(days=2))
        created = assigned + timedelta(seconds=rng.randint(1, 3600))
        provider = rng.choices(range(1, 7), [28, 22, 18, 12, 10, 10])[0]
        transaction_id = make_transaction(player_id, provider, created, "deposit", variant)
        data["experiment_results"].append((1, player_id, transaction_id, variant, assigned))

    for i in range(96_000):
        player_id = i + 1 if i < 10_000 else rng.randint(1, 10_000)
        provider = rng.choices(range(1, 7), [28, 22, 18, 12, 10, 10])[0]
        created = random_time(rng, registration(player_id), END - timedelta(seconds=1))
        kind = rng.choices(["deposit", "withdrawal"], [80, 20])[0]
        make_transaction(player_id, provider, created, kind)

    def kyc_check(player_id, check_type):
        submitted = random_time(rng, registration(player_id), END - timedelta(days=10))
        weights = [70, 24, 6] if player_id in risk_players else [92, 5, 3]
        status = rng.choices(["approved", "rejected", "pending"], weights)[0]
        reason = rng.choice(["document_expired", "details_mismatch", "unreadable_document"]) if status == "rejected" else None
        completed = None if status == "pending" else submitted + timedelta(hours=rng.randint(1, 72))
        data["kyc_checks"].append((player_id, check_type, status, reason, submitted, completed))

    for player_id in range(1, 10_001):
        kyc_check(player_id, "identity")
    for player_id in rng.sample(range(1, 10_001), 5000):
        kyc_check(player_id, rng.choice(["address", "payment_method"]))

    # Documentation-only IPv6 range (RFC 3849), not real customer IPs.
    shared_players = sorted(risk_players)[:300]
    shared_devices = {player_id: i // 3 for i, player_id in enumerate(shared_players)}

    def add_device(player_id, fingerprint):
        first = random_time(rng, registration(player_id), END - timedelta(days=1))
        last = random_time(rng, first, END - timedelta(seconds=1))
        prefix, number = fingerprint.split("-")
        subnet = {"device": 1, "extra": 2, "shared": 3}[prefix]
        ip = f"2001:db8:{subnet}::{int(number) + 1:x}"
        data["player_devices"].append((player_id, fingerprint, ip, first, last))

    for player_id in range(1, 10_001):
        fingerprint = f"shared-{shared_devices[player_id]:04d}" if player_id in shared_devices else f"device-{player_id:05d}"
        add_device(player_id, fingerprint)
    for player_id in rng.sample(range(1, 10_001), 2000):
        add_device(player_id, f"extra-{player_id:05d}")

    eligible = [
        (transaction_id, row)
        for transaction_id, row in enumerate(data["transactions"], 1)
        if row[2] == "deposit" and row[5] == "successful"
        and PROVIDERS[row[1] - 1][1] == "card"
        and row[9] < END - timedelta(days=45)
    ]

    high = [item for item in eligible if item[1][0] in risk_players]
    other = [item for item in eligible if item[1][0] not in risk_players]
    for transaction_id, row in rng.sample(high, 300) + rng.sample(other, 500):
        opened = row[9] + timedelta(days=rng.randint(1, 30))
        status = rng.choices(["open", "won", "lost"], [15, 35, 50])[0]
        resolved = None if status == "open" else opened + timedelta(days=rng.randint(1, 15))
        reason = rng.choice(["unauthorised_payment", "duplicate_charge", "service_dispute"])
        data["chargebacks"].append((transaction_id, row[3], reason, status, opened, resolved))

    for player_id in rng.sample(sorted(risk_players), 350) + rng.sample([p for p in range(1, 10_001) if p not in risk_players], 150):
        detected = random_time(rng, registration(player_id), END - timedelta(days=30))
        status = rng.choices(["suspected", "confirmed", "dismissed"], [25, 55, 20] if player_id in risk_players else [30, 20, 50])[0]
        fraud_type = rng.choice(["bonus_abuse", "multi_accounting", "identity_fraud", "payment_fraud"])
        if player_id in shared_devices:
            fraud_type = rng.choices(["multi_accounting", fraud_type], [70, 30])[0]
        loss = money(rng.uniform(20, 500)) if status == "confirmed" else Decimal("0.00")
        resolved = None if status == "suspected" else detected + timedelta(days=rng.randint(1, 30))
        data["fraud_cases"].append((player_id, fraud_type, status, loss, detected, resolved))

    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reset", action="store_true", help="Replace ALL data in the nine project tables.")
    args = parser.parse_args()

    import psycopg
    from psycopg import sql
    from dotenv import load_dotenv

    load_dotenv()
    data = generate()

    with psycopg.connect(
        host=os.environ["DB_HOST"], port=os.environ["DB_PORT"],
        dbname=os.environ["DB_NAME"], user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
    ) as connection:
        with connection.cursor() as cursor:
            if os.environ["DB_NAME"] != "igaming_analytics":
                raise RuntimeError("The script is restricted to the igaming_analytics database.")

            for table in TABLES:
                cursor.execute(sql.SQL("SELECT EXISTS (SELECT 1 FROM {})").format(sql.Identifier(table)))
                if cursor.fetchone()[0] and not args.reset:
                    raise RuntimeError(f"{table} contains data. Use --reset only to replace all project data.")


            cursor.execute(sql.SQL("TRUNCATE {} RESTART IDENTITY").format(
                sql.SQL(", ").join(map(sql.Identifier, TABLES))
            ))
            for table, columns in TABLES.items():
                statement = sql.SQL("COPY {} ({}) FROM STDIN").format(
                    sql.Identifier(table),
                    sql.SQL(", ").join(sql.Identifier(c.strip()) for c in columns.split(",")),
                )
                with cursor.copy(statement) as copy:
                    for row in data[table]:
                        copy.write_row(row)
                print(f"{table}: {len(data[table]):,} rows")

    print("All data committed successfully.")


if __name__ == "__main__":
    main()
