# Behavioral analysis — dday's actual Claude Code + Codex usage

> Published copy. Private project/vault slugs are replaced with neutral labels (project-a, vault-b, project-c, coursework-final, topic-a); all metrics, dates, and session-id prefixes are unchanged.

This is the empirical foundation for the customization plan in PLAN.md (source project, not included here). Three parallel exploration passes produced this synthesis: one mining `~/.claude/projects/` JSONL transcripts directly, one cross-referencing `~/.codex/sessions/` + `~/Documents/project-c/claudelog/` + the `~/.claude/memory/` system, and one mapping the dashboard's existing extension points (see CODEBASE_MAP.md (source project, not included here)).

Capture window: 2026-04-08 through 2026-04-24 (17 active days, 305 MB JSONL, 113 sessions across 14 project slugs).

---

## 1. Volume and shape

- **357 JSONL files**, **44,320 message lines**, **305 MB on disk**.
- **113 unique sessions** across 14 project slugs.
- Median session: **135 turns** (~33 min wallclock).
- Mean session: **190 turns** (~671 min wallclock — pulled by marathons).
- Max session: **2,673 turns / 64 hours / 155.6M tokens** (`b21f8254`, the obsidian wiki-build pipeline).
- Distribution is **bimodal**: short interactive sessions vs marathon autonomous loops. Generic "average session" stats are misleading.

## 2. Tool usage distribution

Sampled across ~80 representative files:

| Tool | Calls | % of total |
|------|-------|-----------|
| Bash | 1,130 | ~50% |
| Read | 461 | ~20% |
| WebSearch | 203 | ~9% |
| Write | 155 | ~7% |
| Edit | 124 | ~5% |
| Glob | 61 | ~3% |
| WebFetch | 57 | ~2.5% |
| TodoWrite | 39 | ~1.7% |
| mcp__Claude_in_Chrome | 44 | ~2% |
| Grep | 33 | ~1.5% |
| Agent | 21 | ~1% |

**Bash dominates at ~50%.** WebSearch at 9% is unusually high — this is a research-heavy user, not a typical dev. `Agent` calls appear in 42 of 113 sessions with up to 40 fan-outs in a single session (top sessions: 40, 28, 22, 13, 11 sub-agents).

### Skills invoked

`superpowers:using-superpowers` (19), `superpowers:brainstorming` (6), `autoresearch-loop` (4), `graphify` (3), `semantic-scholar` (3), `dday-sf-excel-formatting` (2), `codex:adversarial-review` (2), `claude-md-management:revise-claude-md` (2). Skill cost is currently invisible in the dashboard.

## 3. Model usage

Effective tokens (including cache reads), 150-file sample:

| Model | Token share |
|-------|-------------|
| claude-opus-4-7 | **50.5%** |
| claude-opus-4-6 | 22.4% |
| claude-sonnet-4-6 | 15.8% |
| claude-haiku-4-5 | 11.2% |

Opus = **73% of all spend**. Haiku appears exclusively as sidechain/subagent batch worker. Three-tier pattern is intentional: Opus for interactive/planning, Sonnet mid-weight, Haiku for batch.

## 4. Cache efficiency

- **99.9% cache hit rate** during marathon loops — the same large context re-read hundreds of times.
- Cache creation rate: 7.6%.
- **Cold-input outlier**: session `147e5af2` had 108K uncached input tokens — fresh start in obsidian-vaults without warm cache.
- **Compaction storms**: session `389cefbf` (project-a) triggered auto-compaction **10 times** in a single run, consistently at ~167–196K preTokens. Session `8978beaf` had 5 compaction events. The clearest signal of context-limit stress.

## 5. Project distribution

| Project | Sessions | Lines | % |
|---------|----------|-------|---|
| project-a | 50 | 9,885 | **37.4%** |
| obsidian-vaults/vault-b | 25 | 9,108 | **34.5%** |
| ~/ (home / setup) | 24 | 3,827 | 14.5% |
| coursework-final | 1 | 881 | 3.3% |
| Documents/project-c | 5 | 676 | 2.6% |

**project-a + obsidian-vaults/vault-b = 72% of all activity** — same project conceptually (the same research infrastructure). The home-dir activity is environment/tooling setup, API key management, skill installation, and Claude system configuration. **coursework-final** (1 session, 125M tokens, 38 errors) was a university final project that consumed enormous resources in one burst.

## 6. Recurring task types

Top verbs in user prompts: **run** (56), **generate** (34), **install** (25), **check** (17), **plan** (11), **review** (10), **test** (10), **continue** (6), **fix** (6).

Clusters:
- **Autonomous wiki/research pipeline** — "continue / run / generate" with Markdown targets; sessions running unattended with batch-8 file ingestion.
- **Financial modeling** — SEC XBRL 10-K/10-Q pulls; DCF/comps; KDP/PEPSI/CELH analysis; `.xlsx` generation; WebSearch queries oriented at company fundamentals and bottler distribution.
- **Toolchain/environment setup** — install skill, API key rotation, CLAUDE.md edits (10 edits), settings config, git cleanup.
- **Research writing** — Obsidian vault structuring, wiki schema, entity/concept pages, `semantic-scholar` + `graphify` skill invocations.

Most-touched files (single-session iterations):
- `/vault-b/wiki/index.md` — **24 edits**
- `/vault-b/.claude/worktrees/elastic-allen-f3cbc3/wiki/topic-a/canonical-substrate-v1.md` — **22 edits**
- `/vault-b/CLAUDE.md` — **10 edits**
- `/tmp/build_valuation_xlsx.py` — **10 edits** (iterative Excel model building)

## 7. Time-of-day cadence

- Peak activity: **04:00–05:00 UTC = 10:00–11:00 AM local** (1,980 user messages at hour 10).
- Significant overnight activity at T00–T01 (~900 msgs each) — autonomous loops running unattended.
- Weekend dip (Apr 13 = 290, Apr 15 = 21) but Apr 16 = 4,151 messages (single busiest day).

## 8. Friction signals (the highest-value targets for the dashboard)

These are the patterns the existing Overview/Sessions tabs are blind to. Each maps to a specific upgrade in PLAN.md.

### Friction #1 — Parallel-tool cancellation cascades
51 "Cancelled: parallel tool call" errors across 17 sessions. Pattern: one Bash command in a parallel fan-out fails → all sibling calls cancelled → wasted tool batch. **Maps to:** Phase 2 cancellation-cascade detector.

### Friction #2 — Compaction storm loops
Session `389cefbf` hit auto-compaction 10 times in a single run (~167K preTokens each). Total: 143.5M tokens. Model is repeatedly compacting, re-summarizing, re-running — expensive spiral. **Maps to:** Phase 2 compaction-storm tip.

### Friction #3 — Path/directory confusion at session start
21 "No such file or directory" errors across 15 sessions, often capitalization (`~/Obsidian_Vaults/` vs actual `~/Documents/obsidian-vaults/`). Cluster at session start — model guessing paths from memory. **Maps to:** Phase 1 cold-start tip.

### Friction #4 — Iterative file churn on single targets
Wiki index 24×, canonical-substrate doc 22×, build_valuation_xlsx 10×. Edit→Test→Edit loops indicating model isn't getting output right early. **Maps to:** Phase 1 iterative-edit churn tip.

### Friction #5 — Wiki score-regression anxiety (from claudelog)
Every substantive session involves `scripts/score.py` checks; three separate sessions document false-alarm score regressions (Group B: −0.31, Group C: −0.12). Root causes: orphan .md files without inbound wikilinks, new files lacking 4-key frontmatter, `.edits-queue/` patches missing standard fields. Recurring corrective: "stash + re-baseline before claiming regression." **Maps to:** Phase 5 wiki health widget.

### Friction #6 — Branch/worktree mismatches at handoff
Groups B and C both opened in wrong worktree from what handoff specified (expected `~/Projects/worktrees/autonomy-infra`, got `~/.claude/worktrees/laughing-kapitsa`). Group C documented "fork-point-aware verification checks" as a behavior change. **Maps to:** Phase 1 git_branch column.

### Friction #7 — API endpoint drift / data source unreliability
FMP API: all v3/v4 endpoints 403'd mid-session (migrated to `/stable/`); required probing 66+ endpoints. SSRN: Cloudflare challenge blocked curl/WebFetch requiring full browser automation path. **Maps to:** Phase 3 WebFetch domain breakdown.

### Friction #8 — Financial model calibration bugs
coursework-final Apr 12 had three sequential bugs: unit conversion (percentages stored as 4.18 not 0.0418 → 407% WACC), wrong growth rate (historical artifact vs forward-looking), TV formula double-counted `(1+g)`. All discovered sequentially, not caught upfront. **Maps to:** Phase 5 financial-model preflight checklist.

## 9. Cross-tool patterns (Codex ↔ Claude Code)

Sharp division of labor:

- **Claude Code** = builder + researcher. Long-context, stateful, multi-agent. Parallel research sprints (3-agent dispatches), wiki ingestion, architecture builds, security audits, financial modeling.
- **Codex** = adversarial reviewer + maintenance loop. Three scheduled crons run unattended:
  - `update-agents-md` weekdays at 11am — gpt-5.4 medium reasoning.
  - `dependency-sweep` every 30 days — safe upgrade scan.
  - `weekly-release-notes` Fridays at 9am — draft from merged PRs.
- **Pattern is a deliberate review-gate**: April 22-23 sequence — Claude built tri-temporal workstation spec in Group A, then Codex ran two-pass adversarial review (first pass 14 findings, second pass bypass-path hardening), then Claude incorporated.

This is invisible in the current dashboard. **Maps to:** Phase 4 Codex ingestion + Cross-tool widget; Phase 5 cron status panel.

## 10. Latent backlog (active plans)

Five plans in `~/.claude/plans/`, all unexecuted at capture time:

- `below-is-a-list-velvety-origami` — bulk-download 29 SSRN papers via Chrome MCP (Cloudflare-bypass required). *Mechanical batch task.*
- `conduct-extensive-research-binary-turtle` — 3-agent competitive landscape research, AI + financial data providers. *Deep strategic sprint.*
- `conduct-extensive-research-enumerated-parasol` — TKG-RAR architecture (Temporal Knowledge Graph → Reasoning-Augmented Retrieval), $5k hardware spend (DGX Spark $3,999), 12-week build. *Multi-month engineering.*
- `conduct-extensive-research-inherited-treasure` — AI + Finance lit review, may be substantially complete (160 papers across 3 iterations).
- `conduct-extensive-research-parallel-engelbart` — 3-agent parallel research on emerging AI+Finance academic trends. *Deep academic synthesis.*

**Maps to:** Phase 1 active plans panel.

## 11. Codified preferences (from memory)

Style:
- Values: (1) genuine insight, (2) efficiency, (3) presence, (4) conciseness.
- "Verify before claiming success." Terse, minimal style.
- Prefer editing over creating new files.

Stack:
- Deployment: Cloudflare Workers/Pages only. Never Vercel, AWS.
- Homebrew only, never apt/dnf/pacman.
- Rust, Python, TypeScript/Next.js. ClickHouse + Polars data layer.
- Theme: dark-daltonized (colorblind-accessible).

Workflow:
- Spreadsheet work: `clean-data-xls → xlsx → model skill → audit-xls`. Never single magic tool.
- For research: explicit parallel-agent dispatch, 3-agent cap in-flight.
- Autoresearch loops: `Goal / Scope / Metric / Direction / Verify` framing required.
- Wiki: append-only with date-stamped revisions; 4-key frontmatter (`type/domain/created/updated`); shared meta-files via `.edits-queue/` staging.
- Reviews: short, evidence-backed, severity-ranked, strong findings only. Will say `SHIP` if clean. Never manufacture issues.

Hooks (in `~/.claude/settings.json`):
- `PreToolUse` (Read|Bash): `secret-guard.sh` — blocks credential file reads.
- `PostToolUse` (Edit|Write|NotebookEdit): `scoped-verifier.sh`.
- `SessionStart`: `session-bootstrap.sh` — loads memory, active plans, operating context.
- `Stop`: claudelog reminder + `sync-to-obsidian.sh`.

## 12. Anomalies worth flagging

- **Session `b21f8254`**: 155.6M tokens, 64 hours wallclock, 1.95M output tokens — single most expensive session.
- **Entrypoint split**: 9,821 messages from `claude-desktop` vs 1,820 from `cli` — **84% desktop**. UI/UX should be desktop-first.
- **Only 1 compaction trigger was `manual`** — never manually compacts; relies entirely on auto-trigger at 167K preTokens.
- **coursework-final** had highest error density outside the parallel-cancellation cluster.

---

## What this means for the dashboard

The current Overview/Prompts/Sessions/Projects tabs treat every session/prompt/tool call identically. Given the actual usage profile (marathon autonomous loops, compaction storms, parallel-cancellation cascades, two-project dominance, research-heavy WebSearch usage, cross-tool reviewer/builder split with Codex), the dashboard is **structurally blind to the highest-value signals**.

The good news: most of the upgrades described in PLAN.md require no new instrumentation — the scanner already extracts `git_branch`, `entrypoint`, `cc_version`, `stop_reason`, `is_error`, `is_sidechain`, `agent_id`. The UI just doesn't render them. Phase 1 is mostly "expose what's already in the DB." Phases 2 onward add the genuinely new instrumentation (compaction events, cancellation cascades, Codex ingestion, wiki health, plan status).

See CODEBASE_MAP.md (source project, not included here) for the extension-point catalog.
