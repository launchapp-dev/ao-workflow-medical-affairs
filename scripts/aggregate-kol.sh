#!/usr/bin/env bash
# aggregate-kol.sh — Aggregates monthly KOL update data for the monthly-kol-review workflow
# Reads all KOL update files from the past 30 days and produces a monthly aggregate
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
KOL_UPDATES_DIR="$PROJECT_ROOT/data/kol/updates"
MONTHLY_AGG_DIR="$PROJECT_ROOT/data/kol/monthly-aggregate"
ENGAGEMENT_LOG="$PROJECT_ROOT/data/kol/engagement-log.json"

mkdir -p "$MONTHLY_AGG_DIR"

# Determine current month
MONTH=$(date -u +"%Y-%m")
OUTPUT_FILE="$MONTHLY_AGG_DIR/${MONTH}.json"

echo "Aggregating KOL data for month: $MONTH"

python3 - <<PYEOF
import json
import os
import sys
from datetime import datetime, timedelta, timezone

project_root = "$PROJECT_ROOT"
updates_dir = "$KOL_UPDATES_DIR"
output_file = "$OUTPUT_FILE"
engagement_log_path = "$ENGAGEMENT_LOG"
month_str = "$MONTH"

# Calculate date range: past 31 days
now = datetime.now(timezone.utc)
cutoff = now - timedelta(days=31)

# Load all update files within date range
all_updates = []
if os.path.isdir(updates_dir):
    for fname in sorted(os.listdir(updates_dir)):
        if not fname.endswith(".json"):
            continue
        fpath = os.path.join(updates_dir, fname)
        try:
            with open(fpath) as f:
                data = json.load(f)
            # Parse timestamp from filename (format: YYYYMMDDTHHMMSSZ.json)
            ts_str = fname.replace(".json", "")
            try:
                file_ts = datetime.strptime(ts_str, "%Y%m%dT%H%M%SZ").replace(tzinfo=timezone.utc)
                if file_ts >= cutoff:
                    all_updates.append(data)
            except ValueError:
                # Try loading anyway if timestamp parse fails
                all_updates.append(data)
        except (json.JSONDecodeError, IOError):
            pass

print(f"Loaded {len(all_updates)} update files from past 31 days")

# Load engagement log
engagement_by_kol = {}
if os.path.isfile(engagement_log_path):
    with open(engagement_log_path) as f:
        engagement_log = json.load(f)
    for entry in engagement_log:
        kol_id = entry.get("kol_id")
        if kol_id:
            if kol_id not in engagement_by_kol:
                engagement_by_kol[kol_id] = []
            engagement_by_kol[kol_id].append(entry)

# Aggregate per-KOL activity
kol_activity = {}

for update in all_updates:
    for kol_id in update.get("updated", []):
        if kol_id not in kol_activity:
            kol_activity[kol_id] = {"new_publications": 0, "flags": [], "status": "updated"}
        kol_activity[kol_id]["new_publications"] += 1

    for kol_id in update.get("new", []):
        kol_activity[kol_id] = {"new_publications": 1, "flags": [], "status": "new"}

    for flagged in update.get("flagged", []):
        kol_id = flagged.get("kol_id")
        if kol_id:
            if kol_id not in kol_activity:
                kol_activity[kol_id] = {"new_publications": 0, "flags": [], "status": "updated"}
            kol_activity[kol_id]["flags"].append(flagged.get("flag_reason", "unknown"))

# Add days since last engagement for each KOL
for kol_id, activity in kol_activity.items():
    engagements = engagement_by_kol.get(kol_id, [])
    if engagements:
        last_date_str = max(e.get("date", "1970-01-01") for e in engagements)
        try:
            last_date = datetime.strptime(last_date_str, "%Y-%m-%d").replace(tzinfo=timezone.utc)
            activity["days_since_last_engagement"] = (now - last_date).days
        except ValueError:
            activity["days_since_last_engagement"] = None
    else:
        activity["days_since_last_engagement"] = None

aggregate = {
    "month": month_str,
    "generated_at": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
    "period_start": cutoff.strftime("%Y-%m-%d"),
    "period_end": now.strftime("%Y-%m-%d"),
    "update_files_processed": len(all_updates),
    "kol_activity": kol_activity,
    "summary": {
        "total_kols_active": len(kol_activity),
        "new_kols_identified": sum(1 for v in kol_activity.values() if v["status"] == "new"),
        "kols_flagged": sum(1 for v in kol_activity.values() if v["flags"]),
        "kols_needing_outreach": sum(
            1 for v in kol_activity.values()
            if v.get("days_since_last_engagement") is not None
            and v["days_since_last_engagement"] > 90
        )
    }
}

os.makedirs(os.path.dirname(output_file), exist_ok=True)
with open(output_file, "w") as f:
    json.dump(aggregate, f, indent=2)

print(f"Monthly aggregate written to {output_file}")
print(f"  Total KOLs active: {aggregate['summary']['total_kols_active']}")
print(f"  New KOLs: {aggregate['summary']['new_kols_identified']}")
print(f"  Flagged KOLs: {aggregate['summary']['kols_flagged']}")
print(f"  KOLs needing outreach: {aggregate['summary']['kols_needing_outreach']}")
PYEOF

echo "KOL aggregation complete: $OUTPUT_FILE"
