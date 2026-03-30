import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import random

np.random.seed(42)
random.seed(42)

N = 5000

# --- Customer base ---
customer_ids = [f"CUST_{str(i).zfill(5)}" for i in range(1, N + 1)]

signup_dates = [datetime(2021, 1, 1) + timedelta(days=random.randint(0, 730)) for _ in range(N)]

plans = np.random.choice(["Basic", "Standard", "Premium", "Enterprise"], N, p=[0.35, 0.30, 0.25, 0.10])

regions = np.random.choice(["North", "South", "East", "West", "Central"], N, p=[0.22, 0.18, 0.25, 0.20, 0.15])

age_groups = np.random.choice(["18-25", "26-35", "36-45", "46-55", "55+"], N, p=[0.15, 0.30, 0.28, 0.17, 0.10])

channels = np.random.choice(["Organic", "Paid Search", "Referral", "Social Media", "Direct"], N,
                             p=[0.25, 0.22, 0.18, 0.20, 0.15])

# --- Behavioral metrics ---
monthly_usage = np.where(
    plans == "Enterprise", np.random.normal(850, 120, N),
    np.where(plans == "Premium", np.random.normal(550, 100, N),
    np.where(plans == "Standard", np.random.normal(300, 80, N),
    np.random.normal(120, 50, N))))
monthly_usage = np.clip(monthly_usage, 10, 1200).astype(int)

login_frequency = np.random.poisson(lam=np.where(plans == "Enterprise", 22,
                                    np.where(plans == "Premium", 16,
                                    np.where(plans == "Standard", 10, 6))), size=N)

support_tickets = np.random.poisson(lam=1.5, size=N)

nps_score = np.random.choice(range(0, 11), N,
             p=[0.03, 0.03, 0.04, 0.05, 0.07, 0.08, 0.12, 0.18, 0.18, 0.12, 0.10])

payment_delays = np.random.poisson(lam=0.8, size=N)

contract_months = np.where(plans == "Enterprise", np.random.choice([12, 24, 36], N, p=[0.3, 0.4, 0.3]),
                  np.where(plans == "Premium", np.random.choice([6, 12, 24], N, p=[0.3, 0.5, 0.2]),
                  np.random.choice([1, 3, 6, 12], N, p=[0.4, 0.3, 0.2, 0.1])))

# --- CLV ---
plan_price = {"Basic": 29, "Standard": 59, "Premium": 99, "Enterprise": 299}
monthly_revenue = np.array([plan_price[p] for p in plans])
clv = monthly_revenue * contract_months * np.random.uniform(0.8, 1.3, N)
clv = clv.astype(int)

# --- Cohort assignment (4 cohorts by signup quarter) ---
def assign_cohort(dt):
    q = (dt.month - 1) // 3 + 1
    return f"{dt.year}-Q{q}"

cohorts = [assign_cohort(d) for d in signup_dates]

# --- Lifecycle stage ---
tenure_days = [(datetime(2023, 6, 30) - d).days for d in signup_dates]
def lifecycle_stage(days, usage, logins):
    if days < 30:   return "Onboarding"
    if days < 90:   return "Activation"
    if days < 180:  return "Engagement"
    if usage > 400 and logins > 15: return "Power User"
    if usage < 100 or logins < 3:   return "At Risk"
    return "Retention"

stages = [lifecycle_stage(t, u, l) for t, u, l in zip(tenure_days, monthly_usage, login_frequency)]

# --- Churn label (engineered with realistic signal) ---
churn_prob = (
    0.05
    + (nps_score < 5).astype(float) * 0.25
    + (payment_delays > 2).astype(float) * 0.20
    + (login_frequency < 3).astype(float) * 0.18
    + (monthly_usage < 80).astype(float) * 0.15
    + (support_tickets > 3).astype(float) * 0.10
    - (plans == "Enterprise").astype(float) * 0.15
    - (plans == "Premium").astype(float) * 0.08
    + np.random.normal(0, 0.05, N)
)
churn_prob = np.clip(churn_prob, 0.02, 0.95)
churned = (np.random.rand(N) < churn_prob).astype(int)

churn_dates = []
for i in range(N):
    if churned[i]:
        days_after = random.randint(30, min(tenure_days[i], 365))
        churn_dates.append(signup_dates[i] + timedelta(days=days_after))
    else:
        churn_dates.append(None)

churn_reason = []
for i in range(N):
    if churned[i]:
        if nps_score[i] < 4:        reason = "Poor Experience"
        elif payment_delays[i] > 2:  reason = "Financial Issues"
        elif monthly_usage[i] < 80:  reason = "Low Engagement"
        elif support_tickets[i] > 3: reason = "Support Frustration"
        else:                         reason = np.random.choice(["Competitor", "Product Fit", "Pricing"], p=[0.4, 0.35, 0.25])
    else:
        reason = None
    churn_reason.append(reason)

# --- Build DataFrame ---
df = pd.DataFrame({
    "customer_id":       customer_ids,
    "signup_date":       signup_dates,
    "churn_date":        churn_dates,
    "plan":              plans,
    "region":            regions,
    "age_group":         age_groups,
    "acquisition_channel": channels,
    "cohort":            cohorts,
    "lifecycle_stage":   stages,
    "tenure_days":       tenure_days,
    "monthly_usage_mins": monthly_usage,
    "login_frequency":   login_frequency,
    "support_tickets":   support_tickets,
    "payment_delays":    payment_delays,
    "nps_score":         nps_score,
    "contract_months":   contract_months,
    "monthly_revenue":   monthly_revenue,
    "clv":               clv,
    "churned":           churned,
    "churn_reason":      churn_reason,
})

df["signup_date"] = pd.to_datetime(df["signup_date"]).dt.date
df["churn_date"]  = pd.to_datetime(df["churn_date"]).dt.date

df.to_csv("customers.csv", index=False)
print(f"Dataset saved: {df.shape}")
print(f"Churn rate: {df['churned'].mean():.1%}")
print(df.head(3))
