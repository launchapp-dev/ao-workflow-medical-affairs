# Medical Affairs Pipeline

Automated medical literature monitoring, KOL engagement tracking, and publication planning for pharmaceutical medical affairs teams. Runs weekly PubMed scans, classifies evidence by hierarchy, synthesizes findings into structured summaries, tracks key opinion leaders, and generates advisory board briefings and publication plans.

## Workflow Diagram

```
WEEKLY (Monday 6am)                     MONTHLY (1st of month)        QUARTERLY (Jan/Apr/Jul/Oct)
───────────────────                     ──────────────────────        ───────────────────────────
build-search-queries (command)          aggregate-kol-data (command)  assess-evidence-landscape
         │                                       │                           │
         ▼                                       ▼                           ▼
  fetch-publications ──── none ──► [end]  generate-engagement-plan    generate-publication-plan
  [literature-searcher]                   [briefing-generator]        [briefing-generator]
         │ found
         ▼
  classify-evidence ─── insufficient ─────────────────────────────────────────────┐
  [evidence-classifier]                                                            │
         │ sufficient                                                              │
         ▼                                                                         │
  synthesize-evidence                                                              │
  [synthesizer]                                                                   │
         │                                                                         │
         └───────────────────────────────────────────────────────────────────────►▼
                                                                        update-kol-profiles
                                                                        [kol-tracker]

ON-DEMAND (congress coverage)
──────────────────────────────
fetch-congress-abstracts ──── none ──► [end]
[literature-searcher]
         │ found
         ▼
classify-congress-evidence ──── routine ──► [end]
[evidence-classifier]
         │ noteworthy
         ▼
generate-congress-report
[briefing-generator]
```

## Quick Start

```bash
cd examples/medical-affairs
ao daemon start

# Run a literature scan now
ao workflow run literature-scan

# Trigger congress coverage (specify congress in task description)
ao queue enqueue --title "asco-2026 coverage" --description "asco-2026" --workflow-ref congress-coverage

# Check outputs
ls output/evidence-summaries/
ls output/kol-reports/
ls output/publication-plans/
ls output/congress-reports/
```

## Agents

| Agent | Model | Role |
|---|---|---|
| **literature-searcher** | claude-haiku-4-5 | Queries PubMed E-utilities via fetch MCP, parses XML, deduplicates against seen PMIDs |
| **evidence-classifier** | claude-sonnet-4-6 | Classifies publications by evidence level (meta-analysis → case-report) and therapeutic relevance |
| **synthesizer** | claude-sonnet-4-6 | Cross-study evidence synthesis, identifies trends and knowledge gaps, maintains cumulative evidence base |
| **kol-tracker** | claude-haiku-4-5 | Extracts author networks, updates KOL profiles, assigns engagement tiers, flags outreach opportunities |
| **briefing-generator** | claude-sonnet-4-6 | Generates advisory board briefs, engagement plans, publication plans, congress coverage reports |

## AO Features Demonstrated

| Feature | Where |
|---|---|
| **Scheduled workflows** | Weekly scans (Mon 6am), monthly KOL reviews (1st), quarterly planning (Jan/Apr/Jul/Oct) |
| **Decision contracts** | `fetch-publications` (found/none), `classify-evidence` (sufficient/insufficient), `classify-congress-evidence` (noteworthy/routine) |
| **Phase routing** | Skip synthesis when insufficient evidence; skip congress report for routine congresses; skip entire scan when no new publications |
| **Multi-agent pipeline** | 5 specialized agents across 3 distinct models |
| **Command phases** | `build-search-queries` and `aggregate-kol-data` as bash scripts with Python for reliable YAML/JSON processing |
| **Cumulative data** | `data/summaries/cumulative.json` and `data/kol/profiles.json` grow as persistent institutional memory |
| **Multiple workflows** | 4 distinct workflows (literature-scan, monthly-kol-review, quarterly-publication-plan, congress-coverage) |
| **Sequential thinking MCP** | Used by evidence-classifier for ambiguous study designs, synthesizer for cross-study analysis |

## Requirements

### Tools (no API key needed)
- **PubMed E-utilities** — free public API, up to 3 req/sec without key
- **python3** — for query building and data aggregation scripts (with PyYAML: `pip install pyyaml`)
- **Node.js** — for npx MCP server commands

### MCP Servers (auto-installed via npx)
- `@modelcontextprotocol/server-filesystem` — read/write all data files and reports
- `@modelcontextprotocol/server-fetch` — HTTP requests to PubMed E-utilities API
- `@modelcontextprotocol/server-sequential-thinking` — structured reasoning for evidence synthesis

### Optional
- `NCBI_API_KEY` environment variable — increases PubMed rate limit from 3 to 10 req/sec

## Directory Structure

```
medical-affairs/
├── .ao/workflows/
│   ├── agents.yaml            # 5 agents across 3 models
│   ├── phases.yaml            # 11 phases (agent + command)
│   ├── workflows.yaml         # 4 workflows with decision routing
│   ├── mcp-servers.yaml       # filesystem, fetch, sequential-thinking
│   └── schedules.yaml         # 3 cron schedules
├── config/
│   ├── search-config.yaml     # Therapeutic areas, MeSH terms, keywords
│   ├── kol-config.yaml        # KOL tiers, advisory board criteria
│   ├── product-milestones.yaml # Product lifecycle and publication needs
│   └── congresses.yaml        # Congress calendar with search terms
├── scripts/
│   ├── build-queries.sh       # PubMed query builder
│   └── aggregate-kol.sh       # Monthly KOL data aggregation
├── data/                      # Generated data (gitignored in production)
│   ├── queries/               # PubMed search URL files
│   ├── publications/          # Raw fetched publications + seen-pmids.json
│   ├── classified/            # Evidence-graded publications
│   ├── summaries/             # Per-scan summaries + cumulative.json
│   ├── kol/                   # KOL profiles, updates, engagement log
│   ├── publication-planning/  # Publication pipeline
│   └── congress/              # Congress-specific abstract data
├── output/                    # Human-readable reports
│   ├── evidence-summaries/    # Weekly evidence reports (Markdown)
│   ├── kol-reports/           # Monthly engagement plans (Markdown)
│   ├── publication-plans/     # Quarterly publication plans (Markdown)
│   └── congress-reports/      # Congress coverage reports (Markdown)
└── sample-data/
    └── sample-publications.json  # Example PubMed records for testing
```
