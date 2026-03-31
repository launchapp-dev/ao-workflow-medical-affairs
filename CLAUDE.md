# Medical Affairs Pipeline — Agent Context

## What This Project Does

Automates pharmaceutical medical affairs operations:
- **Weekly**: Scans PubMed for new publications in therapeutic areas (oncology, immunology), classifies evidence by hierarchy, synthesizes findings, updates KOL profiles
- **Monthly**: Aggregates KOL activity, generates prioritized engagement plans for the medical science liaison (MSL) field team
- **Quarterly**: Assesses evidence landscape against product milestones, generates strategic publication plans
- **On-demand**: Monitors major congresses (ASCO, EULAR, ASH, ACR, ESMO) for competitive intelligence and KOL activity

## Key Data Files

| File | Purpose |
|---|---|
| `config/search-config.yaml` | PubMed search configuration: therapeutic areas, MeSH terms, keywords |
| `config/kol-config.yaml` | KOL tier thresholds, advisory board criteria, outreach cadence |
| `config/product-milestones.yaml` | Product Alpha (oncology/NSCLC) and Product Beta (immunology/RA) milestones |
| `config/congresses.yaml` | 5 major oncology/immunology congresses with search terms |
| `data/publications/seen-pmids.json` | Deduplication list — all previously processed PubMed IDs |
| `data/kol/profiles.json` | Persistent KOL database — grows with each scan |
| `data/summaries/cumulative.json` | Rolling evidence base — cumulative synthesis across all scans |
| `data/publication-planning/pipeline.json` | Current publication pipeline |

## Evidence Level Taxonomy

Always use these exact strings:
- `meta-analysis` — pooled quantitative synthesis
- `systematic-review` — structured synthesis without pooling
- `rct` — randomized controlled trial
- `cohort` — prospective/retrospective cohort
- `case-control` — case-control study
- `case-series` — multiple related cases
- `case-report` — single patient
- `review` — narrative review
- `editorial` — commentary/opinion
- `guideline` — clinical practice guideline

## Therapeutic Relevance Taxonomy

Always use these exact strings:
- `critical` — directly addresses primary product indication, competitor outcome data, or safety signal
- `important` — related mechanism, biomarker, adjacent indication
- `background` — general disease biology or epidemiology
- `not-relevant` — outside therapeutic scope

## PubMed API Notes

- Base URL: `https://eutils.ncbi.nlm.nih.gov/entrez/eutils/`
- esearch endpoint: `esearch.fcgi?db=pubmed&term=<query>&retmax=50&sort=pub_date&retmode=json`
- efetch endpoint: `efetch.fcgi?db=pubmed&id=<pmids>&rettype=abstract&retmode=xml`
- Rate limit: 3 req/sec without API key, 10/sec with NCBI_API_KEY env var
- Batch efetch calls: max 20 PMIDs per request

## KOL Profile Structure

```json
{
  "author_id": "rodriguez_m_mskcc",
  "name": "Rodriguez M",
  "affiliation": "Memorial Sloan Kettering Cancer Center",
  "therapeutic_areas": ["oncology"],
  "publication_count": 47,
  "recent_publications": [],
  "co_authors": [],
  "tier": "tier_1",
  "last_seen_date": "2026-03-24",
  "trend": "increasing",
  "engagement_flag": null
}
```

## Output Directories

All final reports go to `output/` as Markdown files:
- `output/evidence-summaries/{YYYY-MM-DD}.md` — weekly evidence summaries
- `output/kol-reports/{YYYY-MM}-engagement-plan.md` — monthly KOL engagement plans
- `output/publication-plans/{quarter}.md` — quarterly publication plans
- `output/congress-reports/{congress-id}.md` — congress coverage reports

## Decision Verdicts

- `fetch-publications`: `found` | `none` (based on whether new publications were retrieved)
- `classify-evidence`: `sufficient` | `insufficient` (sufficient = ≥2 high-evidence OR ≥3 critical-relevance)
- `classify-congress-evidence`: `noteworthy` | `routine` (noteworthy = ≥5 highlights OR any safety signal)
