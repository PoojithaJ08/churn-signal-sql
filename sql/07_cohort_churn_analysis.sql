-- =============================================================
-- ChurnSignal SQL — 07_cohort_churn_analysis.sql
-- Monthly cohort retention & churn rate analysis
-- =============================================================

-- Assigns each customer their signup cohort (month)
-- Then tracks how many are still active in each subsequent month

WITH cohorts AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', customer_since)::DATE AS cohort_month
    FROM customers
),
monthly_activity AS (
    -- All months in which each customer had at least one event
    SELECT DISTINCT
        customer_id,
        DATE_TRUNC('month', event_date)::DATE AS activity_month
    FROM product_events
),
cohort_activity AS (
    SELECT
        c.customer_id,
        c.cohort_month,
        ma.activity_month,
        -- How many months after signup is this activity?
        EXTRACT(YEAR FROM AGE(ma.activity_month, c.cohort_month)) * 12 +
        EXTRACT(MONTH FROM AGE(ma.activity_month, c.cohort_month)) AS months_since_signup
    FROM cohorts c
    LEFT JOIN monthly_activity ma ON c.customer_id = ma.customer_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id) AS cohort_size
    FROM cohorts
    GROUP BY cohort_month
),
retention_matrix AS (
    SELECT
        ca.cohort_month,
        ca.months_since_signup,
        COUNT(DISTINCT ca.customer_id)                               AS retained_customers
    FROM cohort_activity ca
    WHERE ca.months_since_signup >= 0
    GROUP BY ca.cohort_month, ca.months_since_signup
)
SELECT
    rm.cohort_month,
    TO_CHAR(rm.cohort_month, 'Mon YYYY')               AS cohort_label,
    cs.cohort_size,
    rm.months_since_signup,
    rm.retained_customers,
    ROUND(
        rm.retained_customers::NUMERIC / NULLIF(cs.cohort_size, 0) * 100
    , 1)                                               AS retention_rate_pct,
    ROUND(
        (1 - rm.retained_customers::NUMERIC / NULLIF(cs.cohort_size, 0)) * 100
    , 1)                                               AS churn_rate_pct
FROM retention_matrix rm
JOIN cohort_sizes cs ON rm.cohort_month = cs.cohort_month
ORDER BY rm.cohort_month, rm.months_since_signup;

-- =============================================================
-- Monthly overall churn rate (non-cohort, for trending)
-- =============================================================
WITH monthly_starts AS (
    SELECT
        DATE_TRUNC('month', start_date)::DATE AS month,
        COUNT(*)                              AS new_subs
    FROM subscriptions
    GROUP BY DATE_TRUNC('month', start_date)
),
monthly_cancels AS (
    SELECT
        DATE_TRUNC('month', end_date)::DATE   AS month,
        COUNT(*)                              AS cancelled_subs
    FROM subscriptions
    WHERE status = 'cancelled'
    GROUP BY DATE_TRUNC('month', end_date)
),
monthly_active AS (
    SELECT
        DATE_TRUNC('month', start_date)::DATE AS month,
        COUNT(*)                              AS active_count
    FROM subscriptions
    WHERE status = 'active'
    GROUP BY DATE_TRUNC('month', start_date)
)
SELECT
    COALESCE(s.month, c.month)                          AS month,
    COALESCE(s.new_subs, 0)                             AS new_subscriptions,
    COALESCE(c.cancelled_subs, 0)                       AS cancellations,
    ROUND(
        COALESCE(c.cancelled_subs, 0)::NUMERIC /
        NULLIF(COALESCE(s.new_subs, 0) + LAG(COALESCE(s.new_subs,0))
               OVER (ORDER BY COALESCE(s.month, c.month)), 0) * 100
    , 2)                                                AS monthly_churn_rate_pct
FROM monthly_starts s
FULL OUTER JOIN monthly_cancels c ON s.month = c.month
ORDER BY 1;
