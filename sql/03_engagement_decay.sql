-- =============================================================
-- ChurnSignal SQL — 03_engagement_decay.sql
-- Engagement decay score: recent vs. historical usage
-- =============================================================

-- Computes how much a customer's engagement has DECLINED
-- by comparing their last 2 weeks vs. their prior 4-week baseline.
-- Decay score: 0 = no decay, 100 = complete drop-off

CREATE OR REPLACE VIEW vw_engagement_decay AS
WITH recent AS (
    -- Last 2 full weeks of activity
    SELECT
        customer_id,
        AVG(login_count)           AS recent_logins,
        AVG(distinct_features_used)AS recent_features,
        AVG(total_session_sec)     AS recent_session_sec,
        AVG(active_days)           AS recent_active_days,
        SUM(CASE WHEN zero_login_week THEN 1 ELSE 0 END) AS zero_login_weeks_recent
    FROM vw_weekly_usage
    WHERE week_start >= CURRENT_DATE - INTERVAL '2 weeks'
    GROUP BY customer_id
),
baseline AS (
    -- Prior 4 weeks (weeks 3-6 ago)
    SELECT
        customer_id,
        AVG(login_count)            AS baseline_logins,
        AVG(distinct_features_used) AS baseline_features,
        AVG(total_session_sec)      AS baseline_session_sec,
        AVG(active_days)            AS baseline_active_days
    FROM vw_weekly_usage
    WHERE week_start >= CURRENT_DATE - INTERVAL '6 weeks'
      AND week_start <  CURRENT_DATE - INTERVAL '2 weeks'
    GROUP BY customer_id
),
decay_calc AS (
    SELECT
        r.customer_id,
        r.recent_logins,
        b.baseline_logins,
        r.recent_features,
        b.baseline_features,
        r.recent_active_days,
        b.baseline_active_days,
        r.zero_login_weeks_recent,

        -- Login decay ratio (0 = no decay, 1 = complete loss)
        CASE
            WHEN COALESCE(b.baseline_logins, 0) = 0 THEN 0
            ELSE GREATEST(0,
                 (b.baseline_logins - r.recent_logins) / NULLIF(b.baseline_logins, 0)
                )
        END AS login_decay_ratio,

        -- Feature usage decay ratio
        CASE
            WHEN COALESCE(b.baseline_features, 0) = 0 THEN 0
            ELSE GREATEST(0,
                 (b.baseline_features - r.recent_features) / NULLIF(b.baseline_features, 0)
                )
        END AS feature_decay_ratio,

        -- Active days decay ratio
        CASE
            WHEN COALESCE(b.baseline_active_days, 0) = 0 THEN 0
            ELSE GREATEST(0,
                 (b.baseline_active_days - r.recent_active_days) / NULLIF(b.baseline_active_days, 0)
                )
        END AS active_days_decay_ratio
    FROM recent r
    LEFT JOIN baseline b ON r.customer_id = b.customer_id
)
SELECT
    d.customer_id,
    d.recent_logins,
    d.baseline_logins,
    d.recent_features,
    d.baseline_features,
    d.recent_active_days,
    d.baseline_active_days,
    d.zero_login_weeks_recent,
    ROUND(d.login_decay_ratio::NUMERIC,       4) AS login_decay_ratio,
    ROUND(d.feature_decay_ratio::NUMERIC,     4) AS feature_decay_ratio,
    ROUND(d.active_days_decay_ratio::NUMERIC, 4) AS active_days_decay_ratio,

    -- Composite decay score (0–100): weighted average of all decay signals
    ROUND(
        (
            d.login_decay_ratio       * 0.40 +
            d.feature_decay_ratio     * 0.35 +
            d.active_days_decay_ratio * 0.25
        ) * 100
    , 1) AS engagement_decay_score
FROM decay_calc d;

COMMENT ON VIEW vw_engagement_decay IS
    'Compares last-2-week usage vs. 4-week baseline to produce a 0–100 engagement decay score per customer';
