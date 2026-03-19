-- =============================================================
-- ChurnSignal SQL — 06_csm_alerts_view.sql
-- Final CSM-ready alert view — clean, actionable, sortable
-- =============================================================

CREATE OR REPLACE VIEW vw_csm_alerts AS
SELECT
    rs.customer_id,
    rs.company_name,
    rs.industry,
    rs.csm_owner,
    rs.plan_tier,
    rs.account_tier,

    -- Risk assessment
    rs.risk_tier,
    rs.churn_risk_score,
    rs.priority_rank,
    rs.recommended_action,

    -- Usage signals (for CSM context)
    rs.last_event_date,
    rs.days_since_last_activity,
    rs.feature_utilization_pct,
    rs.recent_logins,
    rs.baseline_logins,

    -- Financial impact
    rs.mrr                                   AS monthly_recurring_revenue,
    rs.mrr * 12                              AS annualized_revenue,

    -- Tenure context
    rs.tenure_days,
    ROUND(rs.tenure_days / 30.0, 1)         AS tenure_months,

    -- Decay detail
    rs.engagement_decay_score,
    rs.score_decay,
    rs.score_login_freq,
    rs.score_feature_depth,
    rs.score_recency,

    -- Alert generated timestamp
    NOW()::DATE                              AS alert_date

FROM vw_risk_segments rs
WHERE rs.risk_tier IN ('Critical', 'High', 'Medium')   -- exclude Low-risk from daily alerts
ORDER BY rs.priority_rank, rs.mrr DESC;

-- =============================================================
-- Critical-only fast view — for Slack/email digest
-- =============================================================
CREATE OR REPLACE VIEW vw_critical_alerts AS
SELECT
    customer_id,
    company_name,
    csm_owner,
    plan_tier,
    churn_risk_score,
    days_since_last_activity,
    feature_utilization_pct,
    monthly_recurring_revenue,
    recommended_action,
    alert_date
FROM vw_csm_alerts
WHERE risk_tier = 'Critical'
ORDER BY monthly_recurring_revenue DESC;

COMMENT ON VIEW vw_csm_alerts      IS 'Full CSM alert view: all Medium/High/Critical at-risk customers with context and recommended actions';
COMMENT ON VIEW vw_critical_alerts IS 'Subset of Critical-tier accounts only — for daily digest or Slack alerts';
