# KPI Reconciliation & Metric Governance

**Three teams. Three "active customer" numbers. None of them agreed.**
This project reconciles conflicting KPI definitions across marketing, finance, and product data, separates *legitimate* definitional differences from *actual* data errors, and builds one governed, validated, trustworthy set of numbers.

> **A note on the data:** I generated a synthetic dataset with realistic data-quality problems deliberately seeded into it (duplicate customer identities, refund-timing drift, a timezone defect, missing records, non-sale orders). Using seeded errors means I can **validate my reconciliation against a known ground truth** - I planted exactly 80 duplicate identities, so I can prove my logic caught all 80. The analysis, SQL, and reasoning are the real work; the rows are constructed so that work is verifiable.

---

## The problem

A company's leadership scorecard reports "active customers" three different ways, because three teams each built their own definition:

| Team | Definition of "active" |
|---|---|
| **Marketing** | Opened or clicked an email in the last 90 days |
| **Finance** | Paid for an order this quarter (Q2) |
| **Product** | Placed an order or logged in this month (June) |

In leadership meetings the three numbers disagree, everyone assumes someone's data is broken, and trust erodes. My job: find out *why* they disagree, fix what's actually broken, and publish numbers people can trust.

---

## What I found: the numbers, before and after

| Definition | As reported (naive) | Governed (corrected) |
|---|---|---|
| Marketing | 498 | 498 |
| Finance | 328 | **278** |
| Product | 451 | **459** |
| **Spread (max − min)** | **170** | **220** |

### The key insight

**After cleaning, the numbers still disagree - and the spread got *wider*, not narrower.**

That is the correct outcome. Reconciliation is **not** about forcing three numbers into one. The three definitions genuinely measure different things: a customer who reads every email but hasn't purchased in a year truly *is* marketing-active and truly *isn't* finance-active. Both are right. What was actually broken were the hidden data errors underneath and those I fixed. The remaining disagreement is real and expected, and I documented exactly why.

---

## The data-quality issues I uncovered

All five were found during profiling, before any fixing:

1. **80 duplicate customer identities** - 1,080 accounts represented only 1,000 real people. Counting `customer_id` instead of `customer_unique_id` double-counted 80 customers and exposed **$34K in sales to misattribution**.
2. **Non-sale orders counted as sales** - ~12% of orders were `canceled` or `unavailable`, not real revenue, but still sat in the orders table.
3. **Refund-timing drift** - refunds were recorded 10–40 days after purchase, so a Q2 sale could be refunded in Q3. "Paid this quarter" required a deliberate net-of-refunds decision.
4. **Missing email data** - 306 of 1,000 customers had no email records at all. A naive `INNER JOIN` would silently drop them; "no email record" had to be treated as *not active*, not as an error.
5. **Timezone defect** - login timestamps were stored in US/Pacific while every other source was UTC. **540 login records fell in a different calendar month** once corrected, a defect the product team's raw report couldn't see.

---

## The finance reconciliation (328 → 278)

I decomposed the finance drop into named, quantified causes. The bridge counts *whether each person still qualifies* at each stage - not raw order removals — so a customer with one refunded and one clean order is correctly kept.

| Stage | Count | Change |
|---|---|---|
| Naive (accounts) | 328 | — |
| After deduplication | 326 | −2 |
| After removing non-sales | 295 | −31 |
| After removing refunds (governed) | **278** | −17 |

---

## Governance rules I established

1. Count **people** (`customer_unique_id`), never accounts (`customer_id`).
2. All timestamps in **UTC** (login data converted from Pacific, +7 hours).
3. A **sale** = `delivered` or `shipped` only.
4. **Paid this quarter** = a Q2 sale not refunded as of the as-of date (net-of-refunds).

These are captured in a **[metric catalog](metric_catalog.pdf)** documenting each KPI's definition, source of truth, window, and edge cases — the document that stops the argument.

---

## Validation suite

Before sharing any number, I built a **5-check validation suite** so every figure is traceable and audit-ready:

1. **No person double-counted** in the finance number (PASS: 278 rows = 278 distinct).
2. **No refunded order** in the counted set (PASS at order level; documented a 2-customer edge case where each had a *separate* clean sale and is correctly kept).
3. **Revenue ties to source** — net revenue computed two ways matches to the cent ($415,224.17), proving no join inflated rows.
4. **Timezone conversion is valid** — all 2,743 logins remain valid timestamps after conversion.
5. **Joins don't inflate grain** — orders→payments join preserves the 2,415 order count.

---

## Tools & skills

- **PostgreSQL** - multi-table joins, anti-joins, CTEs, window functions, `COUNT(DISTINCT CASE WHEN…)`, data profiling, validation
- **Power BI** - DAX measures, waterfall visualization, KPI cards, data modeling
- **Data governance** - metric definition, reconciliation, edge-case documentation

---

## Repo contents

```
Data/                    six seeded CSV files (customers, orders, payments, refunds, email_engagement, logins)
SQL/
  00_setup.sql           table creation + row-count check
  01_profiling.sql       finding the data-quality issues
  02_definitions.sql     naive vs governed definitions for all three metrics
  03_validation.sql      the 5-check validation suite
  04_reconciliation.sql  the finance bridge (328 → 278) + cross-cutting findings
Dashboard/
  page1_disagreement.png
  page2_waterfall.png
metric_catalog.pdf       definitions, sources, and edge cases per KPI
README.md
```

---

## Dashboard

**Page 1 — The disagreement:** naive vs governed counts side by side.
![Disagreement](Dashboard/page1_disagreement.png)

**Page 2 — Finance reconciliation waterfall:** how 328 became 278.
![Waterfall](Dashboard/page2_waterfall.png)
