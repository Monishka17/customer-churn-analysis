-- ============================================================
-- Customer Retention & Churn Analysis — SQL Queries
-- Database: PostgreSQL / MySQL compatible
-- Author: Portfolio Project
-- ============================================================

-- ============================================================
-- 0. TABLE SETUP (if loading from CSV into SQL)
-- ============================================================

CREATE TABLE IF NOT EXISTS customers (
    customer_id          VARCHAR(20) PRIMARY KEY,
    signup_date          DATE,
    churn_date           DATE,
    plan                 VARCHAR(20),
    region               VARCHAR(20),
    age_group            VARCHAR(10),
    acquisition_channel  VARCHAR(30),
    cohort               VARCHAR(10),
    lifecycle_stage      VARCHAR(20),
    tenure_days          INT,
    monthly_usage_mins   INT,
    login_frequency      INT,
    support_tickets      INT,
    payment_delays       INT,
    nps_score            INT,
    contract_months      INT,
    monthly_revenue      NUMERIC(10,2),
    clv                  NUMERIC(12,2),
    churned              SMALLINT,
    churn_reason         VARCHAR(50)
);


-- ============================================================
-- 1. OVERALL CHURN RATE
-- ============================================================

SELECT
    COUNT(*)                                            AS total_customers,
    SUM(churned)                                        AS churned_customers,
    ROUND(AVG(churned::NUMERIC) * 100, 2)               AS churn_rate_pct,
    ROUND((1 - AVG(churned::NUMERIC)) * 100, 2)         AS retention_rate_pct
FROM customers;


-- ============================================================
-- 2. CHURN RATE BY PLAN, REGION, AND AGE GROUP
-- ============================================================

SELECT
    plan,
    COUNT(*)                                        AS total,
    SUM(churned)                                    AS churned,
    ROUND(AVG(churned::NUMERIC) * 100, 2)           AS churn_rate_pct,
    ROUND(AVG(clv), 2)                              AS avg_clv,
    ROUND(AVG(monthly_usage_mins), 0)               AS avg_usage_mins
FROM customers
GROUP BY plan
ORDER BY churn_rate_pct DESC;


-- ============================================================
-- 3. COHORT RETENTION — MONTH-OVER-MONTH
-- Using window functions + CTEs
-- ============================================================

WITH cohort_base AS (
    SELECT
        customer_id,
        cohort,
        signup_date,
        COALESCE(churn_date, '2023-06-30') AS effective_end,
        FLOOR(
            EXTRACT(EPOCH FROM (COALESCE(churn_date, '2023-06-30') - signup_date)) / 2592000
        )::INT                              AS months_active
    FROM customers
),
cohort_sizes AS (
    SELECT cohort, COUNT(*) AS cohort_size
    FROM cohort_base
    GROUP BY cohort
),
month_series AS (
    SELECT generate_series(0, 12) AS month_num
),
retention_calc AS (
    SELECT
        cb.cohort,
        ms.month_num,
        COUNT(cb.customer_id) AS retained
    FROM cohort_base cb
    CROSS JOIN month_series ms
    WHERE cb.months_active >= ms.month_num
    GROUP BY cb.cohort, ms.month_num
)
SELECT
    rc.cohort,
    rc.month_num,
    cs.cohort_size,
    rc.retained,
    ROUND(rc.retained::NUMERIC / cs.cohort_size * 100, 1) AS retention_pct
FROM retention_calc rc
JOIN cohort_sizes cs ON rc.cohort = cs.cohort
ORDER BY rc.cohort, rc.month_num;


-- ============================================================
-- 4. FUNNEL DROP-OFF BY LIFECYCLE STAGE
-- ============================================================

SELECT
    lifecycle_stage,
    COUNT(*)                                        AS total_customers,
    SUM(churned)                                    AS churned,
    ROUND(AVG(churned::NUMERIC) * 100, 2)           AS churn_rate_pct,
    ROUND(AVG(monthly_usage_mins), 0)               AS avg_usage,
    ROUND(AVG(login_frequency), 1)                  AS avg_logins,
    ROUND(AVG(clv), 0)                              AS avg_clv
FROM customers
GROUP BY lifecycle_stage
ORDER BY churn_rate_pct DESC;


-- ============================================================
-- 5. HIGH-RISK CUSTOMER SEGMENTS
-- Multi-condition risk scoring using CASE + window functions
-- ============================================================

WITH risk_scores AS (
    SELECT
        customer_id,
        plan,
        region,
        lifecycle_stage,
        nps_score,
        login_frequency,
        monthly_usage_mins,
        payment_delays,
        support_tickets,
        clv,
        churned,
        -- Risk score (0–5)
        (CASE WHEN nps_score        < 5  THEN 2 ELSE 0 END
       + CASE WHEN payment_delays   > 2  THEN 2 ELSE 0 END
       + CASE WHEN login_frequency  < 3  THEN 1 ELSE 0 END
       + CASE WHEN monthly_usage_mins < 80 THEN 1 ELSE 0 END
       + CASE WHEN support_tickets  > 3  THEN 1 ELSE 0 END
        )                                           AS risk_score
    FROM customers
    WHERE churned = 0
),
ranked AS (
    SELECT *,
        NTILE(10) OVER (ORDER BY risk_score DESC, clv DESC) AS risk_decile,
        ROUND(AVG(risk_score) OVER (PARTITION BY plan), 2)  AS avg_plan_risk
    FROM risk_scores
)
SELECT
    customer_id, plan, region, lifecycle_stage,
    nps_score, login_frequency, monthly_usage_mins,
    payment_delays, support_tickets, clv,
    risk_score, risk_decile, avg_plan_risk
FROM ranked
WHERE risk_decile = 1
ORDER BY risk_score DESC, clv DESC
LIMIT 50;


-- ============================================================
-- 6. CHURN SPIKE INVESTIGATION — MONTHLY TREND
-- ============================================================

SELECT
    TO_CHAR(churn_date, 'YYYY-MM')                  AS churn_month,
    COUNT(*)                                        AS churned_customers,
    ROUND(AVG(nps_score), 2)                        AS avg_nps_at_churn,
    ROUND(AVG(tenure_days), 0)                      AS avg_tenure_days,
    STRING_AGG(DISTINCT churn_reason, ', ')         AS reasons_seen,
    LAG(COUNT(*)) OVER (ORDER BY TO_CHAR(churn_date, 'YYYY-MM')) AS prev_month_churns,
    ROUND(
        (COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY TO_CHAR(churn_date, 'YYYY-MM')))::NUMERIC
        / NULLIF(LAG(COUNT(*)) OVER (ORDER BY TO_CHAR(churn_date, 'YYYY-MM')), 0) * 100, 1
    )                                               AS mom_change_pct
FROM customers
WHERE churned = 1
  AND churn_date IS NOT NULL
GROUP BY TO_CHAR(churn_date, 'YYYY-MM')
ORDER BY churn_month;


-- ============================================================
-- 7. CLV BY PLAN AND CHURN STATUS
-- ============================================================

SELECT
    plan,
    churned,
    COUNT(*)                                        AS customers,
    ROUND(AVG(clv), 0)                              AS avg_clv,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY clv), 0) AS median_clv,
    ROUND(SUM(clv), 0)                              AS total_clv,
    ROUND(AVG(monthly_revenue), 2)                  AS avg_monthly_rev
FROM customers
GROUP BY plan, churned
ORDER BY plan, churned;


-- ============================================================
-- 8. ACQUISITION CHANNEL EFFECTIVENESS
-- ============================================================

SELECT
    acquisition_channel,
    COUNT(*)                                        AS total,
    SUM(churned)                                    AS churned,
    ROUND(AVG(churned::NUMERIC) * 100, 2)           AS churn_rate_pct,
    ROUND(AVG(clv), 0)                              AS avg_clv,
    ROUND(AVG(tenure_days), 0)                      AS avg_tenure_days,
    -- rank channels by CLV
    RANK() OVER (ORDER BY AVG(clv) DESC)            AS clv_rank
FROM customers
GROUP BY acquisition_channel
ORDER BY avg_clv DESC;


-- ============================================================
-- 9. CHURN REASON DISTRIBUTION BY PLAN
-- ============================================================

SELECT
    plan,
    churn_reason,
    COUNT(*)                                        AS count,
    ROUND(COUNT(*)::NUMERIC
        / SUM(COUNT(*)) OVER (PARTITION BY plan) * 100, 1) AS pct_within_plan
FROM customers
WHERE churned = 1
GROUP BY plan, churn_reason
ORDER BY plan, count DESC;


-- ============================================================
-- 10. RETENTION RECOMMENDATIONS — HIGH CLV AT-RISK CUSTOMERS
-- ============================================================

SELECT
    c.customer_id,
    c.plan,
    c.region,
    c.clv,
    c.nps_score,
    c.login_frequency,
    c.payment_delays,
    c.lifecycle_stage,
    CASE
        WHEN c.nps_score < 5 AND c.payment_delays > 2 THEN 'CRITICAL — Outreach + Payment Plan'
        WHEN c.nps_score < 5                           THEN 'HIGH — NPS Recovery Campaign'
        WHEN c.payment_delays > 2                      THEN 'HIGH — Billing Support Contact'
        WHEN c.login_frequency < 3                     THEN 'MEDIUM — Re-engagement Email'
        ELSE                                                'LOW — Monitor'
    END                                             AS recommended_action
FROM customers c
WHERE c.churned = 0
  AND (c.nps_score < 6 OR c.payment_delays > 1 OR c.login_frequency < 4)
  AND c.clv > 500
ORDER BY c.clv DESC, c.nps_score ASC
LIMIT 100;
