-- =============================================================
-- ChurnSignal SQL — 05_risk_segmentation.sql
-- Tiered risk segmentation: Critical / High / Medium / Low
-- =============================================================

CREATE OR REPLACE VIEW vw_risk_segments AS
SELECT
    r.*,

    -- Risk tier based on composite score
    CASE
        WHEN r.churn_risk_score >= 75 THEN 'Critical'
        WHEN r.churn_risk_score >= 50 THEN 'High'
        WHEN r.churn_risk_score >= 25 THEN 'Medium'
        ELSE                               'Low'
    END AS risk_tier,

    -- CSM action recommendation
    CASE
        WHEN r.churn_risk_score >= 75 THEN 'Urgent Outreach — Escalate to CSM Lead'
        WHEN r.churn_risk_score >= 50 THEN 'Schedule Executive Business Review'
        WHEN r.churn_risk_score >= 25 THEN 'Send Personalized Usage Tips + Check-in'
        ELSE                               'Monitor — No Immediate Action Required'
    END AS recommended_action,

    -- Revenue impact label
    CASE
        WHEN r.mrr >= 5000 THEN 'High Value'
        WHEN r.mrr >= 1000 THEN 'Mid Market'
        ELSE                    'SMB'
    END AS account_tier,

    -- Combined urgency (Critical accounts with high MRR = top priority)
    CASE
        WHEN r.churn_risk_score >= 75 AND r.mrr >= 5000 THEN 1
        WHEN r.churn_risk_score >= 75                   THEN 2
        WHEN r.churn_risk_score >= 50 AND r.mrr >= 5000 THEN 3
        WHEN r.churn_risk_score >= 50                   THEN 4
        WHEN r.churn_risk_score >= 25                   THEN 5
        ELSE                                                 6
    END AS priority_rank,

    -- Feature utilization percentage
    CASE
        WHEN COALESCE(r.features_in_plan, 0) = 0 THEN NULL
        ELSE ROUND(
            (COALESCE(r.features_used_30d, 0)::NUMERIC
             / NULLIF(r.features_in_plan, 0)) * 100, 1
        )
    END AS feature_utilization_pct

FROM vw_churn_risk_score r;

-- =============================================================
-- Segment summary — useful for exec dashboards
-- =============================================================
CREATE OR REPLACE VIEW vw_risk_segment_summary AS
SELECT
    risk_tier,
    COUNT(*)                                AS customer_count,
    ROUND(AVG(churn_risk_score)::NUMERIC, 1) AS avg_risk_score,
    SUM(mrr)                                 AS total_mrr_at_risk,
    ROUND(AVG(days_since_last_activity)::NUMERIC, 1) AS avg_days_inactive,
    ROUND(AVG(feature_utilization_pct)::NUMERIC, 1)  AS avg_feature_util_pct
FROM vw_risk_segments
GROUP BY risk_tier
ORDER BY
    CASE risk_tier
        WHEN 'Critical' THEN 1
        WHEN 'High'     THEN 2
        WHEN 'Medium'   THEN 3
        WHEN 'Low'      THEN 4
    END;

COMMENT ON VIEW vw_risk_segments        IS 'Tiered churn risk labels, CSM action recommendations, and account priority ranking';
COMMENT ON VIEW vw_risk_segment_summary IS 'Aggregate summary of at-risk MRR and engagement by risk tier';
