-- =============================================================
-- ChurnSignal SQL — 02_usage_features.sql
-- Weekly usage aggregation & feature engineering
-- =============================================================

-- Weekly usage summary per customer
-- Captures login frequency, feature breadth, session depth, API activity
CREATE OR REPLACE VIEW vw_weekly_usage AS
WITH weekly_agg AS (
    SELECT
        e.customer_id,
        DATE_TRUNC('week', e.event_date)::DATE        AS week_start,
        COUNT(DISTINCT e.event_date)                  AS active_days,
        COUNT(DISTINCT e.user_id)                     AS distinct_users,
        COUNT(CASE WHEN e.event_type = 'login'
                   THEN e.event_id END)               AS login_count,
        COUNT(CASE WHEN e.event_type = 'feature_use'
                   THEN e.event_id END)               AS feature_events,
        COUNT(CASE WHEN e.event_type = 'api_call'
                   THEN e.event_id END)               AS api_calls,
        COUNT(CASE WHEN e.event_type = 'export'
                   THEN e.event_id END)               AS exports,
        COUNT(DISTINCT e.feature_name)                AS distinct_features_used,
        COALESCE(AVG(e.session_duration), 0)          AS avg_session_sec,
        SUM(e.session_duration)                       AS total_session_sec
    FROM product_events e
    GROUP BY e.customer_id, DATE_TRUNC('week', e.event_date)
),
-- Fill zero-activity weeks so decay scoring has a full window
customer_week_spine AS (
    SELECT
        c.customer_id,
        d.spine_date AS week_start
    FROM customers c
    CROSS JOIN (
        SELECT DISTINCT DATE_TRUNC('week', spine_date)::DATE AS spine_date
        FROM date_spine
    ) d
    WHERE c.customer_id IN (
        SELECT DISTINCT customer_id FROM subscriptions WHERE status = 'active'
    )
),
filled AS (
    SELECT
        s.customer_id,
        s.week_start,
        COALESCE(w.active_days,           0) AS active_days,
        COALESCE(w.distinct_users,        0) AS distinct_users,
        COALESCE(w.login_count,           0) AS login_count,
        COALESCE(w.feature_events,        0) AS feature_events,
        COALESCE(w.api_calls,             0) AS api_calls,
        COALESCE(w.exports,               0) AS exports,
        COALESCE(w.distinct_features_used,0) AS distinct_features_used,
        COALESCE(w.avg_session_sec,       0) AS avg_session_sec,
        COALESCE(w.total_session_sec,     0) AS total_session_sec
    FROM customer_week_spine s
    LEFT JOIN weekly_agg w
           ON s.customer_id = w.customer_id
          AND s.week_start   = w.week_start
)
SELECT
    f.*,
    -- Derived flags
    CASE WHEN f.login_count = 0 THEN TRUE ELSE FALSE END     AS zero_login_week,
    CASE WHEN f.feature_events = 0 THEN TRUE ELSE FALSE END  AS zero_feature_week,
    -- Rolling 4-week login average (prior weeks only)
    AVG(f.login_count) OVER (
        PARTITION BY f.customer_id
        ORDER BY f.week_start
        ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING
    )                                                         AS rolling_4w_login_avg,
    -- Rolling 4-week feature avg
    AVG(f.distinct_features_used) OVER (
        PARTITION BY f.customer_id
        ORDER BY f.week_start
        ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING
    )                                                         AS rolling_4w_feature_avg
FROM filled f;

COMMENT ON VIEW vw_weekly_usage IS
    'Zero-filled weekly usage metrics per active customer with 4-week rolling baselines';
