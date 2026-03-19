# ChurnSignal SQL — System Architecture

## Overview

ChurnSignal is a **pure SQL analytics pipeline** that detects at-risk SaaS customers using behavioral usage signals. It requires no ML models — all scoring is done with SQL window functions, CTEs, and conditional aggregation.

---

## Data Flow

```
┌─────────────────────────────────────────────────────────┐
│                     DATA SOURCES                        │
│                                                         │
│   product_events  ←  App event logs (login, API, etc)  │
│   customers       ←  CRM / account registry            │
│   subscriptions   ←  Billing system                    │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│               LAYER 1: FEATURE ENGINEERING              │
│                                                         │
│   vw_weekly_usage                                       │
│   • Zero-filled weekly activity per customer            │
│   • Rolling 4-week login & feature baselines            │
│   • Active days, session depth, API call counts         │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│               LAYER 2: DECAY DETECTION                  │
│                                                         │
│   vw_engagement_decay                                   │
│   • Compares last 2 weeks vs. prior 4-week baseline     │
│   • Login decay ratio                                   │
│   • Feature usage decay ratio                           │
│   • Active days decay ratio                             │
│   • Composite decay score (0–100)                       │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│               LAYER 3: RISK SCORING                     │
│                                                         │
│   vw_churn_risk_score                                   │
│   • Engagement decay     (30%)                          │
│   • Login frequency      (25%)                          │
│   • Feature depth        (25%)                          │
│   • Recency              (20%)                          │
│   • Composite score: 0–100                              │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│               LAYER 4: SEGMENTATION                     │
│                                                         │
│   vw_risk_segments                                      │
│   • Critical (75–100): Urgent outreach                  │
│   • High     (50–74):  EBR scheduling                   │
│   • Medium   (25–49):  Usage tips + check-in            │
│   • Low      (0–24):   Monitor only                     │
└──────────────────────────┬──────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────┐
│               LAYER 5: ALERT OUTPUT                     │
│                                                         │
│   vw_csm_alerts        — Full alert view (Med+)         │
│   vw_critical_alerts   — Critical-only digest           │
│   → CSV export via export_alerts.py                     │
│   → Power BI / Tableau / Metabase dashboard             │
└─────────────────────────────────────────────────────────┘
```

---

## Technology Stack

| Layer | Technology |
|-------|-----------|
| Database | PostgreSQL 13+ |
| SQL | ANSI SQL with PG extensions |
| Orchestration | Python 3.9+ (psycopg2) |
| Data Simulation | Python (Faker, random) |
| Visualization | Power BI / Tableau (optional) |
| Scheduling | cron / Airflow / Azure Data Factory |

---

## Scheduling Recommendation

| Job | Frequency | Description |
|-----|-----------|-------------|
| Event ingestion | Real-time / hourly | Load new events from app logs |
| Usage features | Daily (midnight) | Refresh vw_weekly_usage |
| Risk scoring | Daily (1am) | Refresh decay + risk views |
| CSM alert export | Daily (7am) | Email/Slack digest to CSMs |
| Cohort analysis | Weekly (Monday) | Refresh retention matrix |
