# ChurnSignal SQL — Metric Definitions

## Risk Score Components

| Metric | Range | Weight | Description |
|--------|-------|--------|-------------|
| `score_decay` | 0–100 | 30% | Composite engagement decay from vw_engagement_decay |
| `score_login_freq` | 0–100 | 25% | Penalizes low recent login count (0 logins = 100 risk) |
| `score_feature_depth` | 0–100 | 25% | % of plan features NOT used in last 30 days |
| `score_recency` | 0–100 | 20% | Days since last any activity (30+ days = max risk) |
| **`churn_risk_score`** | **0–100** | — | **Weighted composite of all four components** |

---

## Engagement Decay Sub-Scores

| Metric | Formula | Description |
|--------|---------|-------------|
| `login_decay_ratio` | `(baseline_logins - recent_logins) / baseline_logins` | Fractional drop in logins vs. 4-week average |
| `feature_decay_ratio` | `(baseline_features - recent_features) / baseline_features` | Fractional drop in distinct features used |
| `active_days_decay_ratio` | `(baseline_active_days - recent_active_days) / baseline_active_days` | Fractional drop in active days per week |
| `engagement_decay_score` | Weighted avg × 100 | 0 = no decay, 100 = complete engagement loss |

---

## Risk Tiers

| Tier | Score Range | Recommended Action |
|------|------------|-------------------|
| 🔴 Critical | 75–100 | Urgent Outreach — Escalate to CSM Lead |
| 🟠 High | 50–74 | Schedule Executive Business Review |
| 🟡 Medium | 25–49 | Send Personalized Usage Tips + Check-in |
| 🟢 Low | 0–24 | Monitor — No Immediate Action Required |

---

## Account Tiers (by MRR)

| Tier | MRR Threshold |
|------|--------------|
| High Value | ≥ $5,000/mo |
| Mid Market | $1,000–$4,999/mo |
| SMB | < $1,000/mo |

---

## Key Activity Signals

| Signal | Source Table | Description |
|--------|-------------|-------------|
| `login_count` | product_events (event_type = 'login') | Number of login events per week |
| `distinct_features_used` | product_events (event_type = 'feature_use') | Unique feature names accessed per week |
| `api_calls` | product_events (event_type = 'api_call') | API activity (indicates deep integration) |
| `active_days` | product_events | Days with at least one event |
| `avg_session_sec` | product_events (session_duration) | Average session length in seconds |
| `days_since_last_activity` | MAX(event_date) | Days since any product interaction |
| `feature_utilization_pct` | features_used_30d / features_in_plan | % of paid plan features actually used |

---

## Baseline Window Definitions

| Window | Definition |
|--------|-----------|
| Recent | Last 2 full calendar weeks |
| Baseline | Weeks 3–6 prior (4-week window before recent) |
| Score lookback | Last 30 days for feature utilization |
| Cohort analysis | Monthly (DATE_TRUNC to month) |
