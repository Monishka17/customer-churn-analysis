# Customer Retention & Churn Analysis

![Python](https://img.shields.io/badge/Python-3.10-blue?logo=python)
![SQL](https://img.shields.io/badge/SQL-PostgreSQL-336791?logo=postgresql)
![Power BI](https://img.shields.io/badge/Power%20BI-Dashboard-F2C811?logo=powerbi)
![Status](https://img.shields.io/badge/Status-Complete-brightgreen)

## Overview

End-to-end churn analysis on 5,000 customers spanning January 2021 to June 2023. The goal was to identify *why* customers leave, *when* they leave, and *which segments* are most at risk — then translate those findings into concrete retention actions.

---

## Key Results

| Metric | Value |
|---|---|
| Overall Churn Rate | 12.7% |
| Highest-Risk Plan | Basic (22.4% churn) |
| Riskiest Lifecycle Stage | At Risk |
| Top Churn Driver | Poor Experience (NPS < 5) |
| At-Risk Customers Flagged | 340+ |
| Retention Recommendations | 3 actionable strategies |

---

## Project Structure

```
customer-churn-analysis/
├── data/
│   ├── generate_data.py       # Synthetic dataset generator
│   └── customers.csv          # 5,000-row customer dataset (20 features)
├── notebooks/
│   └── churn_analysis.ipynb   # Full EDA, cohort analysis, visualizations
├── sql/
│   └── churn_analysis.sql     # 10 production-ready SQL queries
├── visuals/
│   ├── churn_by_segment.png
│   ├── cohort_retention_heatmap.png
│   ├── lifecycle_funnel.png
│   ├── churn_drivers.png
│   ├── churn_reasons.png
│   └── clv_by_plan.png
├── requirements.txt
└── README.md
```

---

## Analysis Breakdown

### 1. Churn Segmentation
Compared churn rates across plan tiers, regions, age groups, and acquisition channels. Basic plan users churn at 2.3× the rate of Enterprise customers.

### 2. Cohort Retention Matrix
Built a month-over-month retention heatmap across 8 cohorts. Early cohorts (2021-Q1) showed stronger 6-month retention than later cohorts, indicating onboarding improvements are needed.

### 3. Funnel Drop-off Analysis
Mapped customers across 6 lifecycle stages (Onboarding → Activation → Engagement → Retention → At Risk → Power User). Identified the *At Risk* stage as the critical drop-off point with a 38%+ churn rate.

### 4. Root Cause Investigation
Analyzed 5 behavioral signals (NPS score, login frequency, usage minutes, payment delays, support tickets) to isolate the strongest churn predictors. NPS < 5 alone explains 40%+ of churn cases.

### 5. CLV Analysis
Quantified revenue impact of churn by plan tier. Enterprise churners represent 6× the CLV loss of Basic churners — justifying priority treatment for high-value at-risk accounts.

### 6. Risk Scoring & Prioritization
SQL-based multi-factor risk scoring model flags the top 10% of active customers most likely to churn, with recommended actions per risk tier.

---

## SQL Highlights

- Cohort retention matrix using `CTEs + GENERATE_SERIES + window functions`
- Month-over-month churn trend with `LAG()` and `PERCENTILE_CONT()`
- Risk-decile ranking with `NTILE()` and composite scoring
- CLV analysis with `PARTITION BY` aggregations

---

## Retention Recommendations

**1. NPS-Triggered Outreach**
Customers with NPS < 5 are 3× more likely to churn. Automate escalation to the customer success team within 48 hours of a low NPS response.

**2. At-Risk Re-engagement Campaign**
Customers with < 3 logins/month and < 80 usage minutes should receive a personalized email drip + feature walkthrough sequence within 7 days of entering the at-risk stage.

**3. Basic Plan Annual Commitment Offer**
Introduce a discounted annual plan offer at Month 2 for Basic subscribers. Month 2 is the highest drop-off point for this cohort — a price lock creates retention incentive before disengagement sets in.

---

## How to Run

```bash
git clone https://github.com/YOUR_USERNAME/customer-churn-analysis.git
cd customer-churn-analysis

pip install -r requirements.txt

# Generate dataset
python data/generate_data.py

# Open notebook
jupyter notebook notebooks/churn_analysis.ipynb
```

For SQL: load `data/customers.csv` into PostgreSQL using `\copy` or pgAdmin, then run queries from `sql/churn_analysis.sql`.

---

## Tech Stack

- **Python** — pandas, numpy, matplotlib, seaborn
- **SQL** — PostgreSQL (window functions, CTEs, aggregations)
- **Power BI** — Churn rate KPIs, retention trend line, cohort heatmap, CLV by segment
