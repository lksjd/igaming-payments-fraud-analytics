# iGaming Payments & Fraud Analytics — Business Insights

## Executive summary

This portfolio analysis models payment performance, fraud, chargebacks, KYC and customer risk for a fictional iGaming platform during 2025. All records are synthetic; the findings illustrate analytical methods and potential business decisions, not the performance of a real company.

The key opportunities in this simulated scenario are to investigate underperforming payment providers, prioritise fraud and dispute reviews, reduce avoidable KYC friction, and validate payment improvements with controlled experiments.

## 1. Payment performance

| KPI | Result |
|---|---:|
| Total payment attempts | 100,000 |
| Successful | 81,356 |
| Declined | 16,320 |
| Pending | 1,130 |
| Cancelled | 1,194 |
| Payment approval rate (decisioned attempts) | 83.29% |
| Success rate (all attempts) | 81.36% |
| Successful deposit volume | €4,631,543.04 |
| Successful withdrawal volume | €2,011,527.93 |
| Recorded processing fees | €120,588.36 |

Approval rate excludes pending and cancelled attempts; all-attempt success rate does not.

Insufficient funds (5,617) and issuer declines (5,380) account for approximately 67.4% of all declines. Provider timeouts (3,088) and verification requirements (2,235) also merit investigation.

**Recommendations**
- Segment declines by payment method, provider, country and reason, with attempt counts alongside rates.
- Investigate timeout patterns with payment providers and test targeted recovery approaches for retryable failures, rather than retrying every decline.
- Make verification requirements and payment failure messages clearer for genuine players.
- Monitor approval rate, all-attempt success rate, fees and processing time together.

## 2. Payment provider performance

| Provider | Deposit approval rate |
|---|---:|
| InstantBank | 92.71% |
| WalletOne | 89.76% |
| WalletLink | 88.01% |
| BankDirect | 84.93% |
| CardFlow | 82.47% |
| CardBridge | 71.69% |

The deposit decline breakdown shows similar patterns for CardBridge and CardFlow. Insufficient funds and issuer declines account for 68.09% and 67.96% of their respective declined deposits. Further analysis of decline rates relative to decisioned deposit volumes is required to identify potential drivers of lower approval rates.

**Recommendations**

- Compare CardBridge and CardFlow with alternative payment providers within comparable payment methods, countries, transaction amount ranges and customer risk segments to identify potential drivers of lower approval rates.
- Evaluate decline reason distributions, transaction volumes, processing fees, processing times and chargeback rates before considering payment routing changes.
- Validate proposed payment routing changes through controlled A/B experiments, using payment approval rate as the primary success metric and fraud, chargeback and processing cost metrics as guardrails.

## 3. Fraud and chargebacks

| KPI | Result |
|---|---:|
| Eligible successful card deposits | 24,796 |
| Chargebacks | 800 |
| Chargeback rate | 3.23% |
| Total disputed amount | €56,735.73 |
| Won / lost / open cases | 271 / 419 / 110 |
| Win rate among resolved disputes | 39.28% |
| Lost disputed amount | €27,671.51 |
| Open disputed amount | €7,527.30 |
| Recorded fraud cases | 500 |
| Confirmed / suspected / dismissed cases | 215 / 141 / 144 |
| Confirmed fraud loss | €57,311.29 |

Multi-accounting represents the largest recorded confirmed fraud loss (€28,266.11), followed by identity fraud (€13,147.79), payment fraud (€8,240.26) and bonus abuse (€7,657.13).

**Recommendations**
- Prioritise investigations into multi-accounting and identity fraud by combining shared-device signals, matching personal details, payment methods and similar gameplay patterns, while avoiding decisions based on a single indicator.
- Review dispute reasons, evidence quality and response workflows to identify preventable losses.
- Track chargebacks by original deposit cohort, using eligible successful card deposits as the denominator.
- Give open disputes an operational review queue and monitor their subsequent resolution.

## 4. Customer risk and KYC

| Risk level | Players | Share |
|---|---:|---:|
| Low | 9,000 | 90.00% |
| Medium | 676 | 6.76% |
| High | 324 | 3.24% |

The transparent rule-based score combines prior chargebacks, shared devices, elevated decline rates (with a minimum activity requirement) and rejected latest identity checks.

In this same synthetic dataset, 71 of 324 high-risk players (21.9%) have a recorded confirmed fraud case, compared with 87 of 9,000 low-risk players (1.0%). This retrospective overlap illustrates how risk tiers can prioritise reviews; it does not demonstrate future predictive performance.

Latest identity checks show 9,015 approved, 636 rejected and 349 pending players. Approved identity coverage is 90.15%.

**Recommendations**
- Use the high-risk tier as a human review queue, not an automatic account-blocking rule.
- Investigate repeated identity verification failures and lengthy completion times.
- Monitor KYC approval, completion time and outstanding cases by check type.
- Validate risk scoring on a later observation period before considering operational use, and measure false-positive rates and customer impact.

## 5. A/B testing

The simulated October 2025 deposit authorisation experiment compares one observed deposit attempt per participant.

| Metric | A (control) | B (treatment) |
|---|---:|---:|
| Participants | 2,000 | 2,000 |
| Successful deposits | 1,649 | 1,760 |
| Deposit success rate | 82.45% | 88.00% |

- Absolute lift: **+5.55 percentage points**
- Relative lift: **+6.73%**
- Two-sided two-proportion z-test: z = 4.9459, p < 0.001
- Approximate 95% confidence interval for the absolute lift: +3.36 to +7.74 percentage points

Variant B performs significantly better within the simulated experiment. Since the generator intentionally introduces a treatment effect, this is a demonstration of experiment analysis, not evidence that a real payment intervention works.

**Recommendations**
- In a real experiment, predefine the primary outcome, sample size, observation window and stopping rules.
- Monitor fraud, chargebacks, payment fees and processing times as guardrails.
- Consider a gradual rollout only if a real experiment confirms improvement without unacceptable guardrail deterioration.

## 6. Proposed priorities

| Priority | Initiative | Success measures |
|---|---|---|
| High | Investigate underperforming card providers and decline reasons | Approval rate, all-attempt success rate, fees |
| High | Improve fraud and dispute review workflows | Confirmed fraud loss, lost disputed amount, dispute win rate |
| Medium | Improve KYC workflows and review prioritisation | KYC completion time, approved identity coverage, review outcomes |
| Medium | Validate payment improvements experimentally | Absolute success-rate lift, fraud and cost guardrails |

## 7. Limitations and interpretation

- Data is entirely synthetic, and all numerical results are scenario-specific; no real customer, company or transaction data is used.
- Approval rate uses successful and declined attempts; all-attempt success rate uses every attempt.
- The chargeback rate uses successful card deposits before 17 November 2025 under a simulated 45-day maturity rule. November has partial eligibility; December has no eligible deposit cohort. This is not a payment scheme standard.
- Lost disputed amounts exclude additional dispute fees and recoveries. Fraud and chargeback losses should not be added without reconciling potential overlap.
- Risk scores are illustrative year-end snapshot features, not calibrated fraud probabilities. The retrospective comparison is not out-of-sample validation.
- Provider comparisons are descriptive and may be influenced by transaction and customer mix.
- The experiment effect was designed into the synthetic data. Results cannot be used to predict real-world revenue impact.
