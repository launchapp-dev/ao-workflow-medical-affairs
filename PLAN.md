# Medical Affairs Pipeline — Build Plan

## Overview

Medical affairs literature monitoring, KOL engagement tracking, and publication planning
pipeline. Runs weekly PubMed literature scans via fetch MCP, classifies publications by
evidence level and therapeutic relevance, synthesizes findings into structured evidence
summaries, tracks key opinion leader (KOL) engagement from publication authorship, generates
advisory board briefing materials, and produces publication plans aligned with product
lifecycle milestones.

All operations use real, existing tools: `fetch` MCP for PubMed E-utilities API queries
(no API key needed for basic access), `filesystem` MCP for reading/writing all data and
reports, `sequential-thinking` MCP for complex evidence synthesis and KOL network analysis,
`jq` and `grep` via command phases for structured data extraction, and `python3` for
citation parsing and evidence grading logic.

---

## Agents (5)

| Agent | Model | Role |
|---|---|---|
| **literature-searcher** | claude-haiku-4-5 | Fast search — queries PubMed via fetch MCP, parses XML results, extracts metadata |
| **evidence-classifier** | claude-sonnet-4-6 | Evidence grading — classifies publications by evidence level (RCT, meta-analysis, case report, etc.) and therapeutic relevance |
| **synthesizer** | claude-sonnet-4-6 | Evidence synthesis — combines classified publications into structured evidence summaries, identifies trends and gaps |
| **kol-tracker** | claude-haiku-4-5 | KOL management — extracts author networks from publications, updates KOL profiles, tracks engagement history |
| **briefing-generator** | claude-sonnet-4-6 | Report generation — produces advisory board briefs, publication plans, congress coverage reports, monthly digests |

### MCP Servers Used by Agents

- **filesystem** — all agents read/write data files, config, reports
- **fetch** (@modelcontextprotocol/server-fetch) — literature-searcher queries PubMed E-utilities API (esearch, efetch endpoints)
- **sequential-thinking** — evidence-classifier uses for complex evidence hierarchy reasoning; synthesizer uses for cross-study synthesis and gap analysis

---

## Workflows (4)

### 1. `literature-scan` (primary — scheduled weekly on Mondays at 6am)

Core literature monitoring loop: search PubMed -> parse results -> classify evidence -> synthesize findings -> update KOL profiles.

**Phases:**

1. **build-search-queries** (command)
   - Script: `scripts/build-queries.sh`
   - Reads therapeutic areas and search terms from `config/search-config.yaml`
   - Reads date range: last 7 days from current date
   - Builds PubMed E-utilities search URLs for each therapeutic area
   - Writes `data/queries/{timestamp}.json` with search URLs and parameters
   - Timeout: 30 seconds

2. **fetch-publications** (agent: literature-searcher)
   - Reads query URLs from `data/queries/{latest}.json`
   - Uses fetch MCP to query PubMed esearch.fcgi for PMIDs, then efetch.fcgi for full records
   - PubMed E-utilities base URL: `https://eutils.ncbi.nlm.nih.gov/entrez/eutils/`
   - Parses XML responses: extracts PMID, title, authors, journal, abstract, MeSH terms, publication type, DOI
   - Deduplicates against `data/publications/seen-pmids.json`
   - Writes `data/publications/{timestamp}.json` with structured publication records
   - Updates `data/publications/seen-pmids.json` with new PMIDs
   - Decision contract: `{verdict: "found" | "none", count, therapeutic_areas[]}`

3. **classify-evidence** (agent: evidence-classifier)
   - Only runs when verdict is "found"
   - Reads latest publications from `data/publications/{latest}.json`
   - Classifies each publication on two dimensions:
     - **Evidence level**: `meta-analysis` | `systematic-review` | `rct` | `cohort` | `case-control` | `case-series` | `case-report` | `review` | `editorial` | `guideline`
     - **Therapeutic relevance**: `critical` | `important` | `background` | `not-relevant`
   - Uses sequential-thinking for ambiguous cases (e.g., mixed-methods studies, indirect evidence)
   - Writes `data/classified/{timestamp}.json` with evidence-graded publications
   - Decision contract: `{verdict: "sufficient" | "insufficient", high_evidence_count, critical_relevance_count}`

4. **synthesize-evidence** (agent: synthesizer)
   - Only runs when verdict is "sufficient"
   - Reads classified publications from `data/classified/{latest}.json`
   - Groups by therapeutic area and topic
   - Produces structured evidence summaries:
     - Key findings with confidence level
     - Comparison to existing evidence base (reads `data/summaries/cumulative.json`)
     - Knowledge gaps identified
     - Clinical implications
   - Uses sequential-thinking for cross-study synthesis
   - Writes `data/summaries/{timestamp}.json` (per-area summaries)
   - Appends to `data/summaries/cumulative.json` (rolling evidence base)
   - Writes `output/evidence-summaries/{date}.md` (human-readable report)

5. **update-kol-profiles** (agent: kol-tracker)
   - Reads latest publications from `data/publications/{latest}.json`
   - Extracts all authors with affiliations
   - Updates `data/kol/profiles.json`:
     - Publication count, h-index proxy (publication frequency), co-author network
     - Therapeutic area expertise (based on publication topics)
     - Last publication date, publication trend (increasing/stable/decreasing)
   - Identifies new KOLs (authors with >= threshold publications in target areas)
   - Flags engagement opportunities (new high-impact publication, conference presentation)
   - Writes `data/kol/updates/{timestamp}.json` with changes and opportunities

**Routing:**
- `fetch-publications` verdict "none" -> skip remaining phases, end
- `classify-evidence` verdict "insufficient" -> skip synthesize-evidence, proceed to update-kol-profiles
- `classify-evidence` verdict "sufficient" -> proceed to synthesize-evidence, then update-kol-profiles

### 2. `monthly-kol-review` (scheduled monthly, 1st of month at 9am)

Monthly KOL engagement tracking and outreach planning.

**Phases:**

1. **aggregate-kol-data** (command)
   - Script: `scripts/aggregate-kol.sh`
   - Reads all KOL updates from `data/kol/updates/` for the past month
   - Aggregates per-KOL: new publications, co-authorship changes, topic shifts
   - Reads engagement history from `data/kol/engagement-log.json`
   - Writes `data/kol/monthly-aggregate/{month}.json`
   - Timeout: 60 seconds

2. **generate-engagement-plan** (agent: briefing-generator)
   - Reads monthly KOL aggregate and current profiles
   - Reads engagement config from `config/kol-config.yaml` (target KOLs, engagement tiers, outreach cadence)
   - Produces engagement recommendations:
     - Priority outreach targets (new publications, upcoming congresses)
     - Advisory board candidate list with rationale
     - Relationship health scores (based on engagement frequency and recency)
   - Writes `output/kol-reports/{month}-engagement-plan.md`
   - Writes `data/kol/engagement-plan/{month}.json` (structured plan)

### 3. `quarterly-publication-plan` (scheduled quarterly, 1st of Jan/Apr/Jul/Oct at 9am)

Publication planning aligned with product lifecycle.

**Phases:**

1. **assess-evidence-landscape** (agent: synthesizer)
   - Reads cumulative evidence summaries from `data/summaries/cumulative.json`
   - Reads product lifecycle milestones from `config/product-milestones.yaml`
   - Identifies evidence gaps that need to be addressed
   - Maps gaps to publication opportunities (review articles, real-world evidence, guidelines)
   - Uses sequential-thinking for strategic gap analysis
   - Writes `data/publication-planning/{quarter}-landscape.json`

2. **generate-publication-plan** (agent: briefing-generator)
   - Reads evidence landscape assessment
   - Reads current publication pipeline from `data/publication-planning/pipeline.json`
   - Produces quarterly publication plan:
     - Target journals by impact factor and audience
     - Recommended author teams (from KOL profiles)
     - Timeline aligned with congresses and regulatory milestones
     - Gap-filling priorities ranked by strategic value
   - Writes `output/publication-plans/{quarter}.md`
   - Updates `data/publication-planning/pipeline.json`

### 4. `congress-coverage` (on-demand, manually triggered)

Congress/conference abstract monitoring and reporting.

**Phases:**

1. **fetch-congress-abstracts** (agent: literature-searcher)
   - Reads congress config from `config/congresses.yaml` (congress name, date, search terms)
   - Uses fetch MCP to search PubMed for congress-related abstracts
   - Parses and structures abstract data
   - Writes `data/congress/{congress-id}/{timestamp}.json`

2. **classify-congress-evidence** (agent: evidence-classifier)
   - Classifies congress abstracts by relevance and evidence contribution
   - Writes `data/congress/{congress-id}/classified.json`
   - Decision contract: `{verdict: "noteworthy" | "routine", highlight_count}`

3. **generate-congress-report** (agent: briefing-generator)
   - Only runs when verdict is "noteworthy"
   - Produces congress coverage report:
     - Key presentations and their implications
     - Competitive intelligence highlights
     - Action items for medical affairs team
   - Writes `output/congress-reports/{congress-id}.md`

**Routing:**
- `classify-congress-evidence` verdict "routine" -> skip report generation, end
- `classify-congress-evidence` verdict "noteworthy" -> proceed to generate-congress-report

---

## Decision Contracts

### fetch-publications
```json
{
  "verdict": "found | none",
  "count": 15,
  "therapeutic_areas": ["oncology", "immunology"]
}
```

### classify-evidence
```json
{
  "verdict": "sufficient | insufficient",
  "high_evidence_count": 5,
  "critical_relevance_count": 3
}
```

### classify-congress-evidence
```json
{
  "verdict": "noteworthy | routine",
  "highlight_count": 7
}
```

---

## Directory Layout

```
medical-affairs/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   ├── mcp-servers.yaml
│   └── schedules.yaml
├── config/
│   ├── search-config.yaml       # Therapeutic areas, MeSH terms, search keywords
│   ├── kol-config.yaml           # Target KOLs, engagement tiers, outreach cadence
│   ├── product-milestones.yaml   # Product lifecycle milestones for publication planning
│   └── congresses.yaml           # Congress calendar with search terms
├── scripts/
│   ├── build-queries.sh          # Builds PubMed search URLs from config
│   └── aggregate-kol.sh          # Aggregates monthly KOL data
├── data/
│   ├── queries/                  # Generated PubMed search URLs
│   ├── publications/             # Raw and deduplicated publication records
│   │   └── seen-pmids.json       # Deduplication tracking
│   ├── classified/               # Evidence-graded publications
│   ├── summaries/                # Evidence summaries (per-scan and cumulative)
│   │   └── cumulative.json       # Rolling evidence base
│   ├── kol/                      # KOL tracking data
│   │   ├── profiles.json         # Current KOL profiles
│   │   ├── updates/              # Per-scan KOL updates
│   │   ├── engagement-log.json   # Engagement history
│   │   └── engagement-plan/      # Monthly engagement plans
│   ├── publication-planning/     # Publication pipeline data
│   │   └── pipeline.json         # Current publication pipeline
│   └── congress/                 # Congress-specific data
├── output/
│   ├── evidence-summaries/       # Weekly evidence summary reports
│   ├── kol-reports/              # Monthly KOL engagement reports
│   ├── publication-plans/        # Quarterly publication plans
│   └── congress-reports/         # Congress coverage reports
├── sample-data/
│   └── sample-publications.json  # Example PubMed response for testing
├── CLAUDE.md
└── README.md
```

---

## Config Files

### config/search-config.yaml
```yaml
therapeutic_areas:
  - name: oncology
    mesh_terms:
      - "Neoplasms"
      - "Antineoplastic Agents"
    keywords:
      - "checkpoint inhibitor"
      - "CAR-T cell therapy"
      - "tumor microenvironment"
    journals_preferred:
      - "N Engl J Med"
      - "Lancet Oncol"
      - "J Clin Oncol"

  - name: immunology
    mesh_terms:
      - "Immune System Diseases"
      - "Immunotherapy"
    keywords:
      - "biologic therapy"
      - "autoimmune"
      - "IL-17 inhibitor"
    journals_preferred:
      - "N Engl J Med"
      - "Lancet"
      - "Ann Rheum Dis"

search_settings:
  max_results_per_area: 50
  date_range_days: 7
  sort_by: "pub_date"
  retmax: 50
```

### config/kol-config.yaml
```yaml
engagement_tiers:
  tier_1:
    description: "Strategic KOLs — frequent engagement"
    min_publications: 10
    outreach_cadence_days: 30
  tier_2:
    description: "Important KOLs — regular engagement"
    min_publications: 5
    outreach_cadence_days: 60
  tier_3:
    description: "Emerging KOLs — monitoring"
    min_publications: 2
    outreach_cadence_days: 90

advisory_board:
  max_candidates: 15
  diversity_requirements:
    min_institutions: 5
    geographic_spread: true

new_kol_threshold:
  min_publications_in_area: 3
  recent_window_months: 12
```

### config/product-milestones.yaml
```yaml
products:
  - name: "Product Alpha"
    therapeutic_area: oncology
    milestones:
      - name: "Phase III data readout"
        date: "2026-Q2"
        publication_needs:
          - "Primary endpoint manuscript"
          - "Biomarker subgroup analysis"
      - name: "Regulatory submission"
        date: "2026-Q4"
        publication_needs:
          - "Safety profile review"
          - "Real-world evidence summary"
      - name: "Advisory committee meeting"
        date: "2027-Q1"
        publication_needs:
          - "KOL commentary/editorial"
          - "Updated systematic review"

  - name: "Product Beta"
    therapeutic_area: immunology
    milestones:
      - name: "Phase II interim"
        date: "2026-Q3"
        publication_needs:
          - "Dose-response analysis"
          - "Patient-reported outcomes"
```

### config/congresses.yaml
```yaml
congresses:
  - id: asco-2026
    name: "ASCO Annual Meeting 2026"
    therapeutic_area: oncology
    dates:
      start: "2026-05-29"
      end: "2026-06-02"
    search_terms:
      - "ASCO 2026"
      - "American Society of Clinical Oncology"

  - id: eular-2026
    name: "EULAR 2026"
    therapeutic_area: immunology
    dates:
      start: "2026-06-10"
      end: "2026-06-13"
    search_terms:
      - "EULAR 2026"
      - "European Alliance of Associations for Rheumatology"

  - id: ash-2026
    name: "ASH Annual Meeting 2026"
    therapeutic_area: oncology
    dates:
      start: "2026-12-05"
      end: "2026-12-08"
    search_terms:
      - "ASH 2026"
      - "American Society of Hematology"
```

---

## Schedules

```yaml
schedules:
  - id: weekly-literature-scan
    cron: "0 6 * * 1"           # Every Monday at 6am
    workflow_ref: literature-scan
    enabled: true

  - id: monthly-kol-review
    cron: "0 9 1 * *"           # 1st of every month at 9am
    workflow_ref: monthly-kol-review
    enabled: true

  - id: quarterly-publication-plan
    cron: "0 9 1 1,4,7,10 *"   # 1st of Jan/Apr/Jul/Oct at 9am
    workflow_ref: quarterly-publication-plan
    enabled: true
```

---

## Key Design Decisions

1. **PubMed E-utilities via fetch MCP** — PubMed's E-utilities API is free, requires no API key
   for basic access (up to 3 requests/second), and returns structured XML. The fetch MCP can
   hit these endpoints directly. For higher throughput, users can set an NCBI API key in config.

2. **Haiku for search + KOL tracking, Sonnet for classification + synthesis** — Literature
   search and KOL profile updates are structured extraction tasks (fast, repeatable). Evidence
   classification and synthesis require nuanced medical reasoning (study design assessment,
   cross-study comparison).

3. **Cumulative evidence base** — `data/summaries/cumulative.json` acts as institutional memory,
   growing over time. This lets the synthesizer compare new findings against the existing body
   of evidence rather than treating each week's scan in isolation.

4. **Evidence hierarchy classification** — Uses standard evidence pyramid (meta-analysis > RCT >
   cohort > case report etc.) but the classifier can handle nuanced cases (pragmatic trials,
   network meta-analyses, real-world evidence studies).

5. **KOL engagement tiers** — Three-tier system balances engagement effort with strategic value.
   Publication frequency and recency drive tier assignment. The system surfaces engagement
   opportunities (new high-impact paper, upcoming congress presentation) proactively.

6. **Congress coverage as on-demand workflow** — Congresses happen on fixed dates but coverage
   timing varies. The workflow is manually triggered around congress dates rather than on a
   rigid schedule.

7. **Publication planning tied to product lifecycle** — Quarterly plans map evidence gaps to
   product milestones, ensuring publications support regulatory and commercial timelines.
   This is the strategic layer that connects evidence monitoring to business outcomes.

8. **Deduplication via seen-pmids.json** — Simple but effective. PMIDs are unique identifiers.
   Each scan checks against the cumulative list to avoid reprocessing. The file grows linearly
   but PMIDs are small (8-digit integers).
