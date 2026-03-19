"""
run_pipeline.py
---------------
Orchestrates the full ChurnSignal SQL pipeline end-to-end.
Runs all SQL files in order against a PostgreSQL database.

Usage:
    python python/run_pipeline.py

Environment variables (or edit DB_CONFIG below):
    CHURN_DB_HOST, CHURN_DB_PORT, CHURN_DB_NAME, CHURN_DB_USER, CHURN_DB_PASSWORD
"""

import os
import sys
import time
import psycopg2
from pathlib import Path

# ── Database config ─────────────────────────────────────────────────────────
DB_CONFIG = {
    "host":     os.getenv("CHURN_DB_HOST",     "localhost"),
    "port":     int(os.getenv("CHURN_DB_PORT", "5432")),
    "dbname":   os.getenv("CHURN_DB_NAME",     "churndb"),
    "user":     os.getenv("CHURN_DB_USER",     "postgres"),
    "password": os.getenv("CHURN_DB_PASSWORD", "postgres"),
}

SQL_DIR = Path(__file__).parent.parent / "sql"

SQL_FILES = [
    "01_schema.sql",
    "02_usage_features.sql",
    "03_engagement_decay.sql",
    "04_churn_risk_scoring.sql",
    "05_risk_segmentation.sql",
    "06_csm_alerts_view.sql",
]


def run_sql_file(conn, filepath: Path) -> None:
    sql = filepath.read_text(encoding="utf-8")
    with conn.cursor() as cur:
        cur.execute(sql)
    conn.commit()


def run_pipeline() -> None:
    print("=" * 60)
    print("  ChurnSignal SQL — Pipeline Runner")
    print("=" * 60)

    # Connect
    print(f"\n🔌 Connecting to {DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['dbname']}...")
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        print("   Connected ✅")
    except Exception as e:
        print(f"   ❌ Connection failed: {e}")
        sys.exit(1)

    # Run each SQL file
    total_start = time.time()
    for filename in SQL_FILES:
        filepath = SQL_DIR / filename
        if not filepath.exists():
            print(f"\n⚠️  File not found, skipping: {filepath}")
            continue

        print(f"\n▶  Running {filename}...")
        t0 = time.time()
        try:
            run_sql_file(conn, filepath)
            elapsed = time.time() - t0
            print(f"   ✅  Done ({elapsed:.2f}s)")
        except Exception as e:
            print(f"   ❌  Failed: {e}")
            conn.rollback()
            conn.close()
            sys.exit(1)

    conn.close()
    total_elapsed = time.time() - total_start
    print(f"\n{'=' * 60}")
    print(f"  ✅ Pipeline complete in {total_elapsed:.2f}s")
    print(f"{'=' * 60}")
    print("\nRun export_alerts.py to generate the CSM alert CSV.")


if __name__ == "__main__":
    run_pipeline()
