"""
simulate_data.py
----------------
Generates synthetic customer + event data for the ChurnSignal SQL project.
Creates a realistic 30-day usage dataset with churn-like behavioral patterns.

Usage:
    python python/simulate_data.py
    # Outputs: data/simulated_events.csv, data/simulated_customers.csv
"""

import random
import csv
import os
from datetime import date, timedelta
from faker import Faker

fake = Faker()
random.seed(42)

# ── Config ─────────────────────────────────────────────────────────────────────
NUM_CUSTOMERS   = 200
DAYS_OF_HISTORY = 60
OUTPUT_DIR      = os.path.join(os.path.dirname(__file__), "..", "data")
os.makedirs(OUTPUT_DIR, exist_ok=True)

PLAN_TIERS = {
    "starter":    {"mrr_range": (99,  499),  "features": ["dashboard", "reports", "alerts"]},
    "growth":     {"mrr_range": (500, 2999), "features": ["dashboard", "reports", "alerts",
                                                           "api_access", "integrations", "exports"]},
    "enterprise": {"mrr_range": (3000,12000),"features": ["dashboard", "reports", "alerts",
                                                           "api_access", "integrations", "exports",
                                                           "sso", "custom_roles", "audit_logs"]},
}

EVENT_TYPES = ["login", "feature_use", "api_call", "export", "settings_change", "support_ticket"]

INDUSTRIES = ["SaaS", "Healthcare", "Retail", "Finance", "Education",
              "Manufacturing", "Logistics", "Media", "Real Estate"]

REGIONS = ["Northeast", "Southeast", "Midwest", "West", "Southwest",
           "UK", "EU", "APAC", "Canada"]


def random_date(start: date, end: date) -> date:
    return start + timedelta(days=random.randint(0, (end - start).days))


def generate_customers() -> list[dict]:
    customers = []
    today = date.today()
    for i in range(1, NUM_CUSTOMERS + 1):
        plan = random.choice(list(PLAN_TIERS.keys()))
        mrr_lo, mrr_hi = PLAN_TIERS[plan]["mrr_range"]
        customer_since = random_date(today - timedelta(days=730), today - timedelta(days=30))
        customers.append({
            "customer_id":    f"C-{i:04d}",
            "company_name":   fake.company(),
            "industry":       random.choice(INDUSTRIES),
            "csm_owner":      fake.name(),
            "plan_tier":      plan,
            "mrr":            round(random.uniform(mrr_lo, mrr_hi), 2),
            "customer_since": customer_since.isoformat(),
            "region":         random.choice(REGIONS),
        })
    return customers


def generate_events(customers: list[dict]) -> list[dict]:
    """
    Generates realistic event patterns:
      - Healthy customers: consistent daily activity
      - Decaying customers: activity drops off in last 2 weeks
      - Churned customers: zero activity in last 3+ weeks
    """
    today     = date.today()
    start_day = today - timedelta(days=DAYS_OF_HISTORY)
    events    = []
    event_id  = 1

    for cust in customers:
        cid   = cust["customer_id"]
        plan  = cust["plan_tier"]
        feats = PLAN_TIERS[plan]["features"]

        # Assign a churn risk archetype
        archetype = random.choices(
            ["healthy", "decaying", "at_risk", "churned"],
            weights=[0.45, 0.25, 0.20, 0.10]
        )[0]

        for day_offset in range(DAYS_OF_HISTORY):
            current_day = start_day + timedelta(days=day_offset)
            days_ago    = (today - current_day).days

            # Determine activity level based on archetype + recency
            if archetype == "healthy":
                active = random.random() < 0.80
                n_events = random.randint(3, 10) if active else 0

            elif archetype == "decaying":
                # Gradual decay: drops from ~70% to ~20% over last 2 weeks
                if days_ago <= 14:
                    activity_prob = max(0.15, 0.70 - (14 - days_ago) * 0.04)
                else:
                    activity_prob = 0.70
                active   = random.random() < activity_prob
                n_events = random.randint(1, 5) if active else 0

            elif archetype == "at_risk":
                # Active historically, mostly dark recently
                if days_ago <= 21:
                    active = random.random() < 0.15
                else:
                    active = random.random() < 0.65
                n_events = random.randint(1, 3) if active else 0

            else:  # churned
                # No activity in last 30 days
                active   = days_ago > 30 and random.random() < 0.60
                n_events = random.randint(1, 4) if active else 0

            for _ in range(n_events):
                evt_type = random.choices(
                    EVENT_TYPES,
                    weights=[0.35, 0.30, 0.15, 0.08, 0.07, 0.05]
                )[0]
                events.append({
                    "event_id":        event_id,
                    "customer_id":     cid,
                    "user_id":         f"{cid}-U{random.randint(1, 5)}",
                    "event_type":      evt_type,
                    "feature_name":    random.choice(feats) if evt_type == "feature_use" else None,
                    "session_duration":random.randint(30, 1800) if evt_type == "login" else None,
                    "event_date":      current_day.isoformat(),
                    "event_timestamp": f"{current_day.isoformat()} {random.randint(8,22):02d}:{random.randint(0,59):02d}:00",
                })
                event_id += 1

    return events


def write_csv(rows: list[dict], filepath: str) -> None:
    if not rows:
        print(f"⚠️  No data to write for {filepath}")
        return
    with open(filepath, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    print(f"✅  Wrote {len(rows):,} rows → {filepath}")


if __name__ == "__main__":
    print("🔄 Generating synthetic data...")
    customers = generate_customers()
    events    = generate_events(customers)

    write_csv(customers, os.path.join(OUTPUT_DIR, "simulated_customers.csv"))
    write_csv(events,    os.path.join(OUTPUT_DIR, "simulated_events.csv"))

    print(f"\n📊 Summary:")
    print(f"   Customers : {len(customers)}")
    print(f"   Events    : {len(events):,}")
    print(f"   Date range: last {DAYS_OF_HISTORY} days")
    print("\n✅ Done. Load these CSVs into your PostgreSQL database to run the SQL pipeline.")
