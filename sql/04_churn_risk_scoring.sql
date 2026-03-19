-- =============================================================
-- ChurnSignal SQL — 04_churn_risk_scoring.sql
-- Composite churn risk score (0–100) per active customer
-- =============================================================
-- Score components:
--   1. Engagement decay score        (30%) — from vw_engagement_decay
--   2. Login frequency score         (25%) — penalizes low recent logins
--   3. Feature depth score           (25%) — penalizes shallow feature usage
--   4. Plan utilization score        (20%) — % of paid features actually used

CREATE OR REPLACE VIEW vw_churn_risk_score AS
WITH active_customers AS (
    SELECT
        c.customer_id,
        c.company_name,
        c.industry,
        c.csm_owner,
        c.plan_tier,
        c.mrr,
        c.customer_since,
        s.features_enabled,
        ARRAY_LENGTH(s.features_enabled, 1) AS features_in_plan,
        CURRENT_DATE - c.customer_since      AS tenure_days
    FROM customers c
    JOIN subscriptions s
      ON c.customer_id = s.customer_id
     AND s.status = 'active'
),
last_activity AS (
    SELECT
        customer_id,
        MAX(event_date)                              AS last_event_date,
        CURRENT_DATE - MAX(event_date)               AS days_since_last_activity,
        COUNT(DISTINCT feature_name)
            FILTER (WHERE event_date >= CURRENT_DATE - INTERVAL '30 days')
                                                     AS features_used_30d
    FROM product_events
    GROUP BY customer_id
),
score_components AS (
    SELECT
        ac.customer_id,
        ac.company_name,
        ac.industry,
        ac.csm_owner,
        ac.plan_tier,
        ac.mrr,
        ac.tenure_days,
        la.last_event_date,
        la.days_since_last_activity,
        la.features_used_30d,
        ac.features_in_plan,
        ed.engagement_decay_score,
        ed.recent_logins,
        ed.baseline_logins,

        -- Component 1: Engagement decay (0–100, already computed)
        COALESCE(ed.engagement_decay_score, 50)          AS c1_decay,

        -- Component 2: Login frequency risk (0–100)
        -- 0 logins in 2 weeks = 100, 5+ logins = 0
        LEAST(100,
            GREATEST(0,
                100 - (COALESCE(ed.recent_logins, 0) * 20)
            )
        )                                                AS c2_login_freq,

        -- Component 3: Feature depth risk (0–100)
        -- Using < 20% of plan features = high risk
        CASE
            WHEN COALESCE(ac.features_in_plan, 0) = 0 THEN 50
            ELSE LEAST(100,
                GREATEST(0,
                    (1 - (COALESCE(la.features_used_30d, 0)::FLOAT
                         / NULLIF(ac.features_in_plan, 0))
                    ) * 100
                )
            )
        END                                              AS c3_feature_depth,

        -- Component 4: Recency risk (0–100)
        -- 0 days ago = 0 risk, 30+ days = max risk
        LEAST(100,
            COALESCE(la.days_since_last_activity, 30) * (100.0 / 30)
        )                                                AS c4_recency

    FROM active_customers ac
    LEFT JOIN last_activity la     ON ac.customer_id = la.customer_id
    LEFT JOIN vw_engagement_decay ed ON ac.customer_id = ed.customer_id
)
SELECT
    sc.customer_id,
    sc.company_name,
    sc.industry,
    sc.csm_owner,
    sc.plan_tier,
    sc.mrr,
    sc.tenure_days,
    sc.last_event_date,
    sc.days_since_last_activity,
    sc.features_used_30d,
    sc.features_in_plan,
    sc.recent_logins,
    sc.baseline_logins,
    sc.engagement_decay_score,

    -- Individual components (for explainability)
    ROUND(sc.c1_decay::NUMERIC,        1) AS score_decay,
    ROUND(sc.c2_login_freq::NUMERIC,   1) AS score_login_freq,
    ROUND(sc.c3_feature_depth::NUMERIC,1) AS score_feature_depth,
    ROUND(sc.c4_recency::NUMERIC,      1) AS score_recency,

    -- Composite weighted churn risk score (0–100)
    ROUND((
        sc.c1_decay        * 0.30 +
        sc.c2_login_freq   * 0.25 +
        sc.c3_feature_depth* 0.25 +
        sc.c4_recency      * 0.20
    )::NUMERIC, 1)                         AS churn_risk_score

FROM score_components sc;

COMMENT ON VIEW vw_churn_risk_score IS
    'Composite 0–100 churn risk score per active customer, built from 4 weighted behavioral signals';
