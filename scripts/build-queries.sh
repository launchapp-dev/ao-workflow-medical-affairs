#!/usr/bin/env bash
# build-queries.sh — Builds PubMed E-utilities search URLs from search-config.yaml
# Writes data/queries/{timestamp}.json with structured query parameters per therapeutic area
set -euo pipefail

TIMESTAMP=$(date -u +"%Y%m%dT%H%M%SZ")
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
CONFIG="$PROJECT_ROOT/config/search-config.yaml"
OUTPUT_DIR="$PROJECT_ROOT/data/queries"
OUTPUT_FILE="$OUTPUT_DIR/${TIMESTAMP}.json"

mkdir -p "$OUTPUT_DIR"

# Read date_range_days from config (default 7)
DATE_RANGE_DAYS=$(grep 'date_range_days:' "$CONFIG" | awk '{print $2}' | tr -d ' ' || echo "7")
RETMAX=$(grep 'retmax:' "$CONFIG" | awk '{print $2}' | tr -d ' ' || echo "50")

# Calculate date range for PubMed (YYYY/MM/DD format)
if [[ "$(uname)" == "Darwin" ]]; then
  FROM_DATE=$(date -u -v"-${DATE_RANGE_DAYS}d" +"%Y/%m/%d")
else
  FROM_DATE=$(date -u -d "${DATE_RANGE_DAYS} days ago" +"%Y/%m/%d")
fi
TO_DATE=$(date -u +"%Y/%m/%d")

echo "Building PubMed queries for date range: $FROM_DATE to $TO_DATE"

# Parse therapeutic areas from YAML and build queries
# Uses python3 for reliable YAML parsing
python3 - <<PYEOF
import yaml
import json
import sys
import os

config_path = "$CONFIG"
output_file = "$OUTPUT_FILE"
from_date = "$FROM_DATE"
to_date = "$TO_DATE"
retmax = int("$RETMAX")
timestamp = "$TIMESTAMP"

with open(config_path) as f:
    config = yaml.safe_load(f)

base_url = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"
queries = []

for area in config.get("therapeutic_areas", []):
    area_name = area["name"]

    # Build query: combine MeSH terms and keywords
    mesh_parts = [f'"{term}"[MeSH Terms]' for term in area.get("mesh_terms", [])]
    keyword_parts = [f'"{kw}"[All Fields]' for kw in area.get("keywords", [])]

    # (MeSH_1 OR MeSH_2) OR (keyword_1 OR keyword_2)
    all_parts = mesh_parts + keyword_parts
    topic_query = " OR ".join(all_parts)

    # Add date filter
    date_filter = f'("{from_date}"[PDat] : "{to_date}"[PDat])'
    full_query = f"({topic_query}) AND {date_filter}"

    esearch_url = (
        f"{base_url}/esearch.fcgi"
        f"?db=pubmed"
        f"&term={full_query}"
        f"&retmax={retmax}"
        f"&sort=pub_date"
        f"&retmode=json"
    )

    queries.append({
        "therapeutic_area": area_name,
        "query_string": full_query,
        "esearch_url": esearch_url,
        "efetch_base_url": f"{base_url}/efetch.fcgi",
        "date_range": {"from": from_date, "to": to_date},
        "retmax": retmax
    })

output = {
    "timestamp": timestamp,
    "generated_at": timestamp,
    "date_range": {"from": from_date, "to": to_date},
    "queries": queries
}

os.makedirs(os.path.dirname(output_file), exist_ok=True)
with open(output_file, "w") as f:
    json.dump(output, f, indent=2)

print(f"Written {len(queries)} queries to {output_file}")
for q in queries:
    print(f"  [{q['therapeutic_area']}] {q['query_string'][:80]}...")
PYEOF

echo "Query file written: $OUTPUT_FILE"
