-- =============================================================
-- ChurnSignal SQL — 01_schema.sql
-- Database schema for usage-based churn early warning system
-- =============================================================

-- Drop tables if they exist (for clean re-runs)
DROP TABLE IF EXISTS product_events CASCADE;
DROP TABLE IF EXISTS subscriptions CASCADE;
DROP TABLE IF EXISTS customers CASCADE;

-- -------------------------------------------------------------
-- customers: One row per customer account
-- -------------------------------------------------------------
CREATE TABLE customers (
    customer_id       VARCHAR(20)  PRIMARY KEY,
    company_name      VARCHAR(100) NOT NULL,
    industry          VARCHAR(50),
    csm_owner         VARCHAR(100),
    plan_tier         VARCHAR(20)  CHECK (plan_tier IN ('starter', 'growth', 'enterprise')),
    mrr               NUMERIC(10,2),
    customer_since    DATE         NOT NULL,
    region            VARCHAR(50),
    created_at        TIMESTAMP    DEFAULT NOW()
);

-- -------------------------------------------------------------
-- subscriptions: Subscription lifecycle per customer
-- -------------------------------------------------------------
CREATE TABLE subscriptions (
    subscription_id   SERIAL       PRIMARY KEY,
    customer_id       VARCHAR(20)  REFERENCES customers(customer_id),
    plan_tier         VARCHAR(20),
    status            VARCHAR(20)  CHECK (status IN ('active', 'cancelled', 'paused', 'trial')),
    start_date        DATE         NOT NULL,
    end_date          DATE,
    seats_purchased   INT          DEFAULT 1,
    features_enabled  TEXT[],      -- array of feature names included in plan
    updated_at        TIMESTAMP    DEFAULT NOW()
);

-- -------------------------------------------------------------
-- product_events: Raw event log — one row per user interaction
-- -------------------------------------------------------------
CREATE TABLE product_events (
    event_id          BIGSERIAL    PRIMARY KEY,
    customer_id       VARCHAR(20)  REFERENCES customers(customer_id),
    user_id           VARCHAR(50)  NOT NULL,
    event_type        VARCHAR(50)  NOT NULL,   -- e.g. 'login', 'feature_use', 'api_call', 'export'
    feature_name      VARCHAR(100),            -- which product feature was used
    session_duration  INT,                     -- seconds
    event_date        DATE         NOT NULL,
    event_timestamp   TIMESTAMP    NOT NULL,
    metadata          JSONB
);

-- -------------------------------------------------------------
-- Indexes for query performance
-- -------------------------------------------------------------
CREATE INDEX idx_events_customer_date   ON product_events (customer_id, event_date);
CREATE INDEX idx_events_event_type      ON product_events (event_type);
CREATE INDEX idx_events_date            ON product_events (event_date);
CREATE INDEX idx_subscriptions_customer ON subscriptions (customer_id);
CREATE INDEX idx_subscriptions_status   ON subscriptions (status);

-- -------------------------------------------------------------
-- Helper: date_spine view (last 90 days)
-- Used for zero-filling weeks with no activity
-- -------------------------------------------------------------
CREATE OR REPLACE VIEW date_spine AS
SELECT generate_series(
    CURRENT_DATE - INTERVAL '90 days',
    CURRENT_DATE,
    '1 day'::interval
)::DATE AS spine_date;

COMMENT ON TABLE customers       IS 'Master customer account registry';
COMMENT ON TABLE subscriptions   IS 'Subscription lifecycle and plan details per customer';
COMMENT ON TABLE product_events  IS 'Raw granular event log of all product interactions';
