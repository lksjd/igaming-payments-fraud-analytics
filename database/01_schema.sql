CREATE TABLE players (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country VARCHAR(2) NOT NULL,
    registered_at TIMESTAMPTZ NOT NULL,

    account_status VARCHAR(20) NOT NULL
        DEFAULT 'active'
        CHECK (
            account_status IN (
                'active',
                'restricted',
                'closed'
            )
        )
);

CREATE TABLE payment_providers (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    payment_method VARCHAR(30) NOT NULL,

    fee_percentage NUMERIC(5, 2) NOT NULL
        CHECK (fee_percentage BETWEEN 0 AND 100),

    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE transactions (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    player_id BIGINT NOT NULL
        REFERENCES players(id),

    provider_id INTEGER NOT NULL
        REFERENCES payment_providers(id),

    transaction_type VARCHAR(20) NOT NULL
        CHECK (
            transaction_type IN (
                'deposit',
                'withdrawal'
            )
        ),

    amount NUMERIC(12, 2) NOT NULL
        CHECK (amount > 0),

    currency VARCHAR(3) NOT NULL DEFAULT 'EUR'
        CHECK (currency = 'EUR'),

    status VARCHAR(20) NOT NULL
        CHECK (
            status IN (
                'successful',
                'declined',
                'pending',
                'cancelled'
            )
        ),

    decline_reason VARCHAR(100),

    processing_time_ms INTEGER
        CHECK (processing_time_ms >= 0),

    fee_amount NUMERIC(12, 2) NOT NULL DEFAULT 0
        CHECK (fee_amount >= 0),

    created_at TIMESTAMPTZ NOT NULL,

    CHECK (
        (status = 'declined' AND decline_reason IS NOT NULL)
        OR
        (status <> 'declined' AND decline_reason IS NULL)
    )
);

CREATE TABLE kyc_checks (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    player_id BIGINT NOT NULL
        REFERENCES players(id),

    check_type VARCHAR(30) NOT NULL
        CHECK (
            check_type IN (
                'identity',
                'address',
                'payment_method'
            )
        ),

    status VARCHAR(20) NOT NULL
        CHECK (
            status IN (
                'approved',
                'rejected',
                'pending'
            )
        ),

    rejection_reason VARCHAR(100),

    submitted_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ,

    CHECK (
        completed_at IS NULL
        OR completed_at >= submitted_at
    ),

    CHECK (
        (status = 'pending' AND completed_at IS NULL)
        OR
        (status <> 'pending' AND completed_at IS NOT NULL)
    ),

    CHECK (
        (status = 'rejected' AND rejection_reason IS NOT NULL)
        OR
        (status <> 'rejected' AND rejection_reason IS NULL)
    )
);

CREATE TABLE player_devices (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    player_id BIGINT NOT NULL
        REFERENCES players(id),

    device_fingerprint VARCHAR(100) NOT NULL,
    ip_address INET NOT NULL,

    first_seen_at TIMESTAMPTZ NOT NULL,
    last_seen_at TIMESTAMPTZ NOT NULL,

    UNIQUE (player_id, device_fingerprint),

    CHECK (last_seen_at >= first_seen_at)
);

CREATE TABLE chargebacks (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    transaction_id BIGINT NOT NULL UNIQUE
        REFERENCES transactions(id),

    amount NUMERIC(12, 2) NOT NULL
        CHECK (amount > 0),

    reason VARCHAR(100) NOT NULL,

    status VARCHAR(20) NOT NULL
        CHECK (
            status IN (
                'open',
                'won',
                'lost'
            )
        ),

    opened_at TIMESTAMPTZ NOT NULL,
    resolved_at TIMESTAMPTZ,

    CHECK (
        resolved_at IS NULL
        OR resolved_at >= opened_at
    ),

    CHECK (
        (status = 'open' AND resolved_at IS NULL)
        OR
        (status <> 'open' AND resolved_at IS NOT NULL)
    )
);

CREATE TABLE fraud_cases (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    player_id BIGINT NOT NULL
        REFERENCES players(id),

    fraud_type VARCHAR(30) NOT NULL
        CHECK (
            fraud_type IN (
                'bonus_abuse',
                'multi_accounting',
                'identity_fraud',
                'payment_fraud'
            )
        ),

    status VARCHAR(20) NOT NULL
        CHECK (
            status IN (
                'suspected',
                'confirmed',
                'dismissed'
            )
        ),

    financial_loss NUMERIC(12, 2) NOT NULL DEFAULT 0
        CHECK (financial_loss >= 0),

    detected_at TIMESTAMPTZ NOT NULL,
    resolved_at TIMESTAMPTZ,

    CHECK (
        resolved_at IS NULL
        OR resolved_at >= detected_at
    ),

    CHECK (
        (status = 'suspected' AND resolved_at IS NULL)
        OR
        (status <> 'suspected' AND resolved_at IS NOT NULL)
    )
);

CREATE TABLE experiments (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    name VARCHAR(150) NOT NULL UNIQUE,
    description TEXT NOT NULL,

    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ NOT NULL,

    CHECK (ended_at > started_at)
);

CREATE TABLE experiment_results (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    experiment_id INTEGER NOT NULL
        REFERENCES experiments(id),

    player_id BIGINT NOT NULL
        REFERENCES players(id),

    transaction_id BIGINT NOT NULL UNIQUE
        REFERENCES transactions(id),

    variant CHAR(1) NOT NULL
        CHECK (variant IN ('A', 'B')),

    assigned_at TIMESTAMPTZ NOT NULL,

    UNIQUE (experiment_id, player_id)
);