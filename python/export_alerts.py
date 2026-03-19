"""
export_alerts.py
----------------
Queries the vw_csm_alerts view and exports results to CSV.
Useful for sharing with CSM teams or loading into dashboards.

Usage:
    python python/export_alerts.py
"""

import os
import csv
import psycopg2
from datetime import date
from pathlib import Path

DB_CONFIG = {
    "host":     os.getenv("CHURN_DB_HOST",     "localhost"),
    "port":     int(os.getenv("CHURN_DB_PORT", "5432")),
    "dbname":   os.getenv("CHURN_DB_NAME",     "churndb"),
    "user":     os.getenv("CHURN_DB_USER",     "postgres"),
    "password": os.getenv("CHURN_DB_PASSWORD", "postgres"),
}

OUTPUT_DIR = Path(__file__).parent.parent / "data"
OUTPUT_DIR.mkdir(exist_ok=True)

QUERY = """
SELECT
    customer_id,
    company_name,
    industry,
    csm_owner,
    plan_tier,
    account_tier,
    risk_tier,
    churn_risk_score,
    recommended_action,
    last_event_date,
    days_since_last_activity,
    feature_utilization_pct,
    recent_logins,
    baseline_logins,
    monthly_recurring_revenue,
    annualized_revenue,
    tenure_months,
    engagement_decay_score,
    alert_date
FROM vw_csm_alerts
ORDER BY priority_rank, monthly_recurring_revenue DESC;
"""


def export_alerts():
    print("🔌 Connecting to database...")
    conn = psycopg2.connect(**DB_CONFIG)
    cur = conn.cursor()

    print("📋 Querying vw_csm_alerts...")
    cur.execute(QUERY)
    rows = cur.fetchall()
    cols = [desc[0] for desc in cur.description]

    outfile = OUTPUT_DIR / f"csm_alerts_{date.today().isoformat()}.csv"
    with open(outfile, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(cols)
        writer.writerows(rows)

    print(f"✅ Exported {len(rows)} at-risk accounts → {outfile}")
    cur.close()
    conn.close()


if __name__ == "__main__":
    export_alerts()
