# iGaming Payments & Fraud Analytics

An end-to-end analytics portfolio project combining iGaming domain knowledge with PostgreSQL, Python and Power BI. It explores payment performance, provider efficiency, fraud and chargebacks, KYC operations, customer risk and controlled experimentation on a fictional gaming platform.

**All records are synthetic.** The project contains no real player or employer data, and its findings are illustrative rather than production business results.

## Key findings

| Metric | Result |
|---|---:|
| Payment attempts | 100,000 |
| Payment approval rate | 83.29% |
| Successful deposit volume | €4.63M |
| Confirmed fraud loss | €57,311.29 |
| Chargeback rate | 3.23% |
| High-risk players | 324 (3.24%) |
| Approved identity coverage | 90.15% |
| Simulated A/B deposit success-rate lift | +5.55 pp |

- CardBridge has the lowest deposit approval rate (71.69%); InstantBank has the highest (92.71%). Differences warrant further analysis of customer and transaction mix, fees, decline reasons and fraud exposure.
- Insufficient funds and issuer declines represent approximately 67.4% of all declines.
- Multi-accounting accounts for the largest share of confirmed fraud losses in the simulated data.
- Variant B reaches an 88.00% deposit success rate, compared with 82.45% for Variant A. The simulated difference is statistically significant (z = 4.9459, p < 0.001), with an approximate 95% confidence interval of +3.36 to +7.74 percentage points.

For the detailed interpretation and recommendations, see [Business Insights](business_insights.md).

## Dashboard previews

### Payments Overview

Payment approval rates, deposit and withdrawal volumes, processing fees, monthly payment volume trends, deposit decline reasons by provider and share of successful transactions by provider.

![Payments Overview](screenshots/payments_performance.png)

### Fraud & Chargebacks

Confirmed fraud cases and losses, dispute outcomes, chargeback rates by original deposit cohort, and breakdowns by reason and fraud type.

![Fraud and Chargebacks](screenshots/fraud_chargebacks.png)

### Customer Risk & KYC

Customer risk distribution, approved identity coverage, KYC approval and processing times, rejection reasons and a high-risk review queue.

![Customer Risk and KYC](screenshots/customer_risk_kyc.png)

### A/B Testing

A simulated October 2025 deposit authorisation experiment with 4,000 randomly assigned participants, variant-level results, absolute and relative lift, and a two-proportion z-test.

![A/B Testing](screenshots/ab_testing.png)

## Technology stack

| Technology | Purpose |
|---|---|
| PostgreSQL | Relational schema, business rules, analytical queries and reporting views |
| Python 3.12 | Reproducible synthetic data generation and data quality validation |
| Psycopg 3 | PostgreSQL connectivity and bulk loading using COPY |
| Power BI Desktop | Interactive reporting, data modelling and dashboard design |
| DAX | KPIs, time intelligence, risk metrics and experiment calculations |

## Data and architecture

The generator uses a fixed random seed (42) to simulate activity throughout 2025. All monetary values are in EUR and reporting dates use UTC.

| Table | Rows |
|---|---:|
| players | 10,000 |
| payment_providers | 6 |
| transactions | 100,000 |
| kyc_checks | 15,000 |
| player_devices | 12,000 |
| chargebacks | 800 |
| fraud_cases | 500 |
| experiments | 1 |
| experiment_results | 4,000 |

**Pipeline:** Python synthetic data generation → PostgreSQL → SQL analysis and reporting views → Power BI model and DAX → dashboards and business recommendations.

The relational schema includes primary and foreign keys, uniqueness constraints, identity columns and business-rule checks. The validation script checks row counts, event chronology, chargeback eligibility, experiment consistency and payment fees.

### Power BI data model

Three fact tables share dimensions in a fact constellation (galaxy) schema, with seven one-to-many, single-direction relationships.

- **Facts:** FactPayments, FactFraud, FactKYC
- **Dimensions:** DimDate, DimPlayers, DimProviders

FactPayments has one row per payment attempt, with related chargeback and experiment attributes. FactFraud has one row per fraud case, and FactKYC has one row per KYC check. DimPlayers contains one year-end customer risk snapshot per player.

![Power BI data model](screenshots/data_model.png)

## SQL analysis

| File | Analysis |
|---|---|
| [01_payment_analysis.sql](analysis/01_payment_analysis.sql) | Payment KPIs, monthly trends, declines and country performance |
| [02_provider_analysis.sql](analysis/02_provider_analysis.sql) | Provider rankings, effective fees and decline breakdowns |
| [03_chargeback_analysis.sql](analysis/03_chargeback_analysis.sql) | Eligible deposit cohorts, dispute outcomes and chargeback rates |
| [04_fraud_analysis.sql](analysis/04_fraud_analysis.sql) | Confirmed losses, fraud trends and shared-device clusters |
| [05_kyc_analysis.sql](analysis/05_kyc_analysis.sql) | KYC performance, rejection reasons and identity coverage |
| [06_risk_scoring.sql](analysis/06_risk_scoring.sql) | Rule-based scoring, review queue and retrospective fraud overlap |
| [07_ab_testing.sql](analysis/07_ab_testing.sql) | Variant performance, lift, z-test, confidence interval and balance checks |

The analyses demonstrate joins, CTEs, conditional aggregation, window functions, ranking, cohort-based metrics and statistical calculations.

## Reproduce the project locally

### 1. Set up Python

From the repository root, create a virtual environment using Python 3.12:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```

On macOS/Linux, activate the environment using `source .venv/bin/activate` instead.

### 2. Configure PostgreSQL

Create a local database named `igaming_analytics` (for example, in pgAdmin). Copy `.env.example` to `.env` and set your own PostgreSQL connection parameters. Change the example port if your PostgreSQL server uses a different one.

Run [database/01_schema.sql](database/01_schema.sql) in the newly created database.

### 3. Generate and validate data

From the repository root:

```bash
python scripts/test_connection.py
python scripts/generate_data.py
python scripts/validate_data.py
```

The generator refuses to replace existing data unless explicitly passed `--reset`. Use that flag only on a disposable project database when you intend to delete and regenerate all nine project tables.

### 4. Run the SQL analysis

Execute the numbered queries in the `analysis/` directory in order. Run each SELECT independently in pgAdmin if you want to inspect each result.

Execute the CREATE VIEW statement at the start of `06_risk_scoring.sql` before running [database/03_views.sql](database/03_views.sql). The latter creates the Power BI reporting views and includes a key uniqueness check.

### 5. Rebuild the Power BI report

Connect Power BI Desktop to your local PostgreSQL database using Import mode. Import the following tables and views, and use the indicated model names:

| PostgreSQL source | Power BI model table |
|---|---|
| vw_bi_payments | FactPayments |
| vw_bi_fraud | FactFraud |
| vw_bi_kyc | FactKYC |
| vw_bi_players | DimPlayers |
| payment_providers | DimProviders |

Create DimDate using the DAX expression in [powerbi/dax_measures.txt](powerbi/dax_measures.txt), mark it as a date table and configure the documented column sorting.

Create these active one-to-many relationships with single-direction filtering from the dimension to the fact:

| Dimension key | Fact key |
|---|---|
| DimDate[Date] | FactPayments[payment_date] |
| DimDate[Date] | FactFraud[detection_date] |
| DimDate[Date] | FactKYC[submission_date] |
| DimPlayers[player_id] | FactPayments[player_id] |
| DimPlayers[player_id] | FactFraud[player_id] |
| DimPlayers[player_id] | FactKYC[player_id] |
| DimProviders[id] | FactPayments[provider_id] |

Add the documented DAX measures and import the [report theme](igaming_analytics.json). Use the dashboard previews as the layout reference. Preserve the full-experiment filter for A/B Testing and avoid filtering the chargeback rate denominator by chargeback outcome or reason.

## Metric definitions and limitations

- **Payment approval rate:** successful attempts divided by successful plus declined attempts. Pending and cancelled attempts are excluded. All-attempt success rate includes every attempt.
- **Chargeback rate:** chargebacks divided by eligible successful card deposits. The simulation imposes a 45-day maturity rule, so only deposits before 17 November 2025 qualify. This is not a payment scheme standard. Chargeback trends are based on original deposit dates.
- **Customer risk:** illustrative points for chargebacks (40), shared devices (35), elevated decline rates (15) and rejected latest identity verification (10). The high-risk threshold is 50 points. Scores support manual review only, not automatic blocking decisions.
- **Identity coverage:** players with approved latest identity checks divided by all players in the year-end snapshot.
- **A/B testing:** one observed deposit attempt per participant; treatment success probabilities were intentionally increased by the generator. Statistical significance in the simulation is not evidence that a real intervention would work.
- Fraud losses and lost disputed amounts are reported separately because potential overlap has not been reconciled.
- Provider comparisons are descriptive; risk scoring has not been validated out of sample.

## Repository structure

```text
igaming-payments-fraud-analytics/
├── analysis/                  # Seven SQL analysis files
├── database/
│   ├── 01_schema.sql
│   └── 03_views.sql
├── scripts/
│   ├── generate_data.py
│   ├── test_connection.py
│   └── validate_data.py
├── powerbi/
│   ├── dax_measures.txt
│   └── igaming_analytics.pbix
├── screenshots/               # Four report pages and data model
├── igaming_analytics.json     # Power BI report theme
├── business_insights.md
├── requirements.txt
├── .env.example
├── .gitignore
└── README.md
```

## About this portfolio project

This project connects hands-on analytical skills with professional experience in iGaming KYC, fraud investigations, transaction monitoring and complaints handling. It focuses on translating payment and risk data into clear, actionable business insights.
