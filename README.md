# 📉 ChurnSignal SQL — Usage-Based Churn Early Warning System

> A production-style SQL analytics project that detects at-risk SaaS customers **before** they churn — using behavioral usage signals, engagement decay scoring, and tiered risk segmentation.

---

## 🎯 Business Problem

Customer churn is expensive. Most churn prediction systems react **after** cancellation. This project builds a **proactive early warning system** that flags customers 30–60 days before likely churn using observable usage behavior — no ML required, just smart SQL.

**Impact:**
- 📉 Reduces churn by flagging at-risk accounts early enough for intervention
- 💰 Modeled estimate (illustrative, on sample data): ~$500K annual revenue protection IF a ~5% churn reduction were achieved on a $10M ARR book — not realised savings
- 🔁 Feeds CSM (Customer Success Manager) workflows with actionable, tiered risk scores

---

## 🗂️ Project Structure

```
churn-signal-sql/
│
├── sql/
│   ├── 01_schema.sql                  # Database schema: users, events, subscriptions
│   ├── 02_usage_features.sql          # Weekly usage aggregation & feature engineering
│   ├── 03_engagement_decay.sql        # Rolling decay score: recent vs. historical usage
│   ├── 04_churn_risk_scoring.sql      # Composite risk score (0–100)
│   ├── 05_risk_segmentation.sql       # Tiered segmentation: Critical / High / Medium / Low
│   ├── 06_csm_alerts_view.sql         # Final CSM-ready alert view
│   └── 07_cohort_churn_analysis.sql   # Monthly cohort retention & churn rate analysis
│
├── python/
│   ├── simulate_data.py               # Synthetic data generator (30-day usage patterns)
│   ├── run_pipeline.py                # Orchestrates SQL execution end-to-end
│   └── export_alerts.py              # Exports CSM alerts to CSV
│
├── data/
│   └── sample_alerts_output.csv       # Sample output: at-risk customers with scores
│
├── docs/
│   ├── architecture.md                # System design & data flow
│   └── metric_definitions.md          # All KPIs and score definitions
│
├── .gitignore
└── README.md
```

---

## 🧠 How It Works

### Signal Pipeline

```
Raw Events (login, feature_use, api_call)
        ↓
  Weekly Usage Aggregation
        ↓
  Engagement Decay Score
  (last 2 weeks vs. prior 4 weeks)
        ↓
  Composite Risk Score (0–100)
  [login_freq + feature_depth + recency + plan_fit]
        ↓
  Risk Tier: Critical / High / Medium / Low
        ↓
  CSM Alert View (sortable, filterable, actionable)
```

### Risk Score Components

| Signal | Weight | Description |
|--------|--------|-------------|
| Login frequency decay | 30% | Drop in logins vs. 4-week baseline |
| Feature usage breadth | 25% | # of distinct features used recently |
| Days since last activity | 25% | Recency of any product interaction |
| Plan utilization ratio | 20% | % of paid features being used |

---

## 🚀 Quick Start

### Prerequisites
- PostgreSQL 13+ (or any ANSI SQL-compatible DB)
- Python 3.9+ (for data simulation & pipeline runner)

### Setup

```bash
# Clone the repo
git clone https://github.com/Poojithaj08/churn-signal-sql.git
cd churn-signal-sql

# Install Python dependencies
pip install psycopg2-binary pandas faker

# Generate synthetic data
python python/simulate_data.py

# Run full SQL pipeline
python python/run_pipeline.py

# Export CSM alert report
python python/export_alerts.py
```

### Or run SQL directly in order:
```sql
-- Execute in sequence:
\i sql/01_schema.sql
\i sql/02_usage_features.sql
\i sql/03_engagement_decay.sql
\i sql/04_churn_risk_scoring.sql
\i sql/05_risk_segmentation.sql
\i sql/06_csm_alerts_view.sql
\i sql/07_cohort_churn_analysis.sql
```

---

## 📊 Sample Output

| customer_id | company | risk_tier | churn_score | last_login_days | feature_usage_pct | csm_action |
|-------------|---------|-----------|-------------|-----------------|-------------------|------------|
| C-1042 | Acme Corp | 🔴 Critical | 87 | 21 | 12% | Urgent Outreach — Escalate to CSM Lead |
| C-2087 | RetailCo | 🔴 Critical | 81 | 14 | 19% | Urgent Outreach — Escalate to CSM Lead |
| C-3301 | DevStudio | 🔴 Critical | 79 | 24 | 22% | Urgent Outreach — Escalate to CSM Lead |
| C-0578 | HealthNet | 🟠 High | 71 | 9 | 28% | Schedule Executive Business Review |

*(Top rows of [`data/sample_alerts_output.csv`](data/sample_alerts_output.csv) — 12 sample alerts in total.)*

---

## 🔍 Key SQL Techniques Used

- **Window functions**: `LAG()`, `LEAD()`, `ROW_NUMBER()`, `NTILE()` for trend detection
- **CTEs**: Multi-step feature engineering with readable, modular logic
- **Conditional aggregation**: `CASE WHEN` scoring inside aggregates
- **Date spine joins**: Full calendar join to detect zero-activity weeks
- **Cohort analysis**: `DATE_TRUNC` + self-join for monthly retention matrices

---

## 📐 Architecture

See [`docs/architecture.md`](docs/architecture.md) for the full data flow diagram.

---

## 👩‍💻 Author

**Poojitha J.**  
Senior SAP Consultant & Data Engineer | SAP S/4HANA · SQL · Python · Snowflake  
[LinkedIn](https://linkedin.com/in/poojithaj11) · [GitHub](https://github.com/Poojithaj08)

---

## 📄 License

MIT License — free to use, adapt, and build upon.
