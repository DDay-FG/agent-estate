# Gym Corpus Warehouse Design

**Date:** 2026-07-15  
**Status:** Approved (Option B)  
**Owner:** Darrell Day  
**Scope:** Local historical ChatGPT, Claude.ai, Claude Code, Codex, and recovered external-disk agent history

## Bottom line

The Gym will treat Darrell's historical agent data as a durable evidence corpus, not as a pile of excerpts or a training-format export. Immutable source artifacts remain untouched. A local SQLite warehouse stores a scrubbed, normalized, searchable representation with exact source provenance, deterministic identity, resumable imports, versioned derivations, and additive profile evidence. The existing 67-nugget ledger remains intact and is upgraded in place.

The first production run must ingest every accessible corpus identified in the July 15 audit, deduplicate overlapping exports, mine previously unmined sessions, and produce evidence-backed outputs about Darrell's written voice, explicit opinions, correction patterns, agent/harness strengths, and successful working conditions. History that is proven by a manifest but whose archive is absent must be registered as unavailable, not silently counted as ingested.

## Goals

1. Preserve maximum reusable value from historical conversations without modifying source files.
2. Make every normalized message and every derived claim traceable to a source artifact and locator.
3. Separate observations, inferences, profile claims, and training materializations.
4. Support deterministic, incremental reruns without duplicate sessions, messages, evidence, or claims.
5. Retain the authored language needed for voice analysis while excluding harness-injected turns and separating likely dictation, quotations, and pasted/tool-generated text.
6. Surface tangible value now: reports, evidence ledgers, search, correction mining, strengths, opinions, working conditions, and exportable SFT/DPO/eval views.
7. Keep all processing local. Never send corpus content to a network service.

## Non-goals

- The warehouse will not claim causal proof from observational conversation history. It may report associations and recurrent conditions.
- The first release will not automatically deploy profile claims into agent instructions or promote them to trusted status.
- Training JSONL is not a source of truth and will not replace normalized evidence.
- Missing archives will not be reconstructed from filenames or manifests alone.
- The design does not retain live credentials in normalized text.

## Audited source inventory

| Source | Location | Audited availability | Initial handling |
|---|---|---:|---|
| Claude Code | `~/.claude/projects/**/*.jsonl` | 1,712 files, about 2.5 GB | Streaming JSONL importer |
| Codex | `~/.codex/sessions/**/*.jsonl` | 663 files, about 1.9 GB | Streaming rollout importer |
| ChatGPT account export | `chatgpt-export.zip` | 1,705 conversations, 2023-03 through 2026-04 | Read only `conversations-*.json` zip members; do not inflate attachments |
| Claude.ai account export | `claude-ai-export.tar.gz` | 544 conversations, 2025-10 through 2026-04 | Read only `conversations.json` member |
| Partial account export | Downloads `...batch-0000/conversations.json` | 106 conversations, 2025-07 through 2026-03 | Account-schema importer; deduplicate by provider IDs and content |
| External-disk conversation archives | Two accessible `*_conversation*_archive.json` files | 49 messages across two artifacts | Simple archive importer; content-hash duplicate suppression |
| External-disk WSL Claude/Codex history | Hydration manifest only | Manifest proves 98 Claude and 11 Codex files; source tar not found | Register `manifest_only` / `unavailable`; do not count as imported |

Counts above are audit observations, not hard-coded acceptance counts. Import summaries must report actual current counts and deviations.

## Storage architecture

The existing `~/.agents/gym/ledger.db` becomes the single operational warehouse. All schema changes are additive. The current `nuggets` table and its 67 rows remain valid and readable through the existing `Ledger` API.

SQLite settings:

- `PRAGMA journal_mode=WAL`
- `PRAGMA foreign_keys=ON`
- `PRAGMA synchronous=NORMAL`
- `PRAGMA busy_timeout=5000`
- database and state directory permissions remain `0600` and `0700`
- explicit integer `PRAGMA user_version` migrations, executed transactionally
- batched writes, one transaction per source file/member where practical

### Core source and import tables

`corpus_sources`

- deterministic `id`
- provider, artifact kind, absolute path, optional archive member
- availability: `available`, `manifest_only`, or `unavailable`
- size, modification time, trusted checksum or bounded fingerprint
- observed date range and JSON metadata
- created and last-observed timestamps

`corpus_import_runs`

- run ID, source ID, importer name/version, input fingerprint
- status, start/end timestamps, row counts, warning/error summary
- a successful `(source_id, importer_version, input_fingerprint)` is idempotent

`corpus_sessions`

- deterministic ID derived from provider and stable external identity
- provider, external ID, title, project/cwd, model, start/end timestamps
- optional duplicate-of pointer and metadata

`corpus_session_sources`

- many-to-many link from a canonical session to every source artifact and exact locator that supplied it
- allows overlapping exports/backups to strengthen preservation without duplicating canonical sessions

`corpus_messages`

- deterministic ID, session ID, stable external ID when available
- parent external ID, sequence, role, timestamp, model, modality, synthetic flag
- scrubbed full-text content hash, raw locator, and metadata
- uniqueness by stable provider identity when present; otherwise by deterministic locator/content key

`corpus_content_blocks`

- message ID, stable block sequence, kind, scrubbed text, text hash
- raw locator, scrubbed-match count, metadata
- FTS5 index over scrubbed text when FTS5 is available; indexed `LIKE`/hash access remains functional without it

`corpus_tool_events` and `corpus_attachments`

- metadata-only normalized records linked to messages
- tool names, result/error state, MIME/type, filenames, sizes, and raw locators
- large attachment bodies are not copied into SQLite in this release

### Evidence and analysis tables

`corpus_derivation_runs`

- deterministic extractor name/version, parameters, input fingerprint, timing, and status

`corpus_evidence`

- typed evidence span linked to session/message/block
- evidence kind, scrubbed excerpt, character offsets where reliable, detector/version, confidence, metadata
- immutable for a derivation run

`corpus_signals`

- normalized observations such as correction class, explicit opinion, writing-mode estimate, strength indicator, outcome marker, or working-condition feature
- value JSON, confidence, polarity, and evidence link

`corpus_episodes` and `corpus_episode_messages`

- bounded work episodes grouped by session/turn windows
- outcome label, confidence, project/domain, and measurable conditions such as correction density, iteration count, tool usage, completion language, and user approval markers

### Profile and nugget lineage

`profile_claims`

- stable claim identity, category, current state, confidence, approval state, created/updated timestamps

`profile_claim_revisions`

- append-only statement/reasoning revisions with extractor/run attribution

`profile_claim_evidence`

- support, contradiction, or boundary evidence; weight and provenance

`nugget_revisions`, `nugget_evidence`, and `nugget_status_events`

- append-only history around the existing P0 nuggets
- initial migration snapshots each existing nugget without changing its JSON or status
- subsequent edits and transitions are auditable rather than destructive

### Indexes and integrity

Required indexes cover provider/external session IDs, session message order, message timestamps/roles/content hashes, source availability/fingerprint, evidence kind/message, signal kind/subtype, episode outcome, claim category/state, and all foreign-key join columns. Foreign-key checks and an explicit warehouse audit command are release gates.

## Deterministic identity and deduplication

All internal IDs are SHA-256-derived strings with a type prefix. The identity hierarchy is:

1. provider plus stable external session/message ID;
2. provider plus source-relative locator and timestamp;
3. provider plus canonicalized content hash and bounded context.

Source artifacts are never discarded as duplicates. They are registered independently and linked to canonical sessions/messages. Exact content duplicates are suppressed at the canonical layer. Possible near-duplicates remain separate and can be linked with a confidence-bearing duplicate signal; they are not silently merged.

## Import adapters

Each adapter yields common `SessionRecord`, `MessageRecord`, `ContentBlockRecord`, `ToolEventRecord`, and `AttachmentRecord` values. Importers stream or bound memory usage where source formats permit.

### Claude Code

- Parse JSONL incrementally.
- Ignore sidechains for Darrell-profile analysis but retain their session/source metadata.
- Reassemble progressive assistant blocks by API message ID.
- Classify human user turns separately from `tool_result`, slash-command echo, task notification, system-reminder, and other harness-injected pseudo-user turns.
- Preserve cwd/project, session ID, UUID, timestamp, model, tool-use metadata, and exact line locators.

### Codex

- Parse session metadata, event messages, response items, and turn context incrementally.
- Prefer `event_msg.user_message` / `agent_message` for visible conversation text.
- Retain response-item tool and reasoning metadata without mistaking injected developer/tool content for human prose.
- Preserve session ID, cwd, timestamps, model context, and line locators.

### ChatGPT

- Open the companion zip in place and load only `conversations-*.json` members.
- Traverse conversation mapping trees, preserving parent identity and deterministic sibling order.
- Normalize author role, timestamps, model metadata, text blocks, tool metadata, and archive member/JSON locators.
- Never extract attachment payloads as a side effect of conversation import.

### Claude.ai / account schema

- Read only `conversations.json` from the tar archive or the standalone partial export.
- Normalize `chat_messages`, sender/role, content blocks, UUIDs, timestamps, model/project metadata, and JSON locators.
- Canonicalize overlapping conversation/message UUIDs across the full and partial exports.

### External-disk simple archives

- Normalize the documented `messages` arrays and role/content/timestamp fields.
- Deduplicate copied archive files by content fingerprint while retaining every source path.

### Manifest-only history

- Register the hydration manifest and each summarized corpus group with expected counts/bytes.
- Mark as unavailable until the actual tar or extracted files are found.
- Exclude from imported message totals and expose the gap in every coverage report.

## Secret handling and privacy

Normalized text passes through the existing deterministic scrubber before database insertion. The database stores the complete scrubbed text, not only excerpts. The original artifact path, archive member, JSON/line locator, and content hash remain available for local reinspection. Scrub counts are retained, raw secret values are not.

Personal names, organizations, preferences, and other ordinary PII remain because Darrell's profile is the subject of the warehouse. The system does not make network calls. Reports default to evidence snippets rather than whole conversations, and all generated files inherit private permissions.

## Analysis pipeline

All analysis is versioned and rerunnable. Deterministic extractors run first; profile synthesis operates over their structured evidence.

1. **Correction mining:** interruptions, negations, re-asks, denied/blocked actions, constraint restatements, scope corrections, naming corrections, and dissatisfaction-to-resolution sequences. The recovered P1 resume bug must be fixed by restoring enough prior context when a file grows.
2. **Explicit opinions:** high-precision first-person directives and evaluative statements, with subject, polarity, modality, strength, and boundary language. Quotes and agent-authored restatements are excluded from primary evidence.
3. **Authored prose and voice:** human-only text with likely dictation, pasted material, quoted passages, boilerplate, commands, and short acknowledgments labeled separately. Features include sentence/paragraph length, punctuation, contractions, discourse markers, imperatives, hedging, intensifiers, revision patterns, vocabulary, and representative evidence.
4. **Agent/harness strengths:** evidence of effective decomposition, orchestration, debugging, verification, interface specification, prompt correction, tool selection, review discipline, and recovery from agent failure.
5. **Episodes and outcomes:** group work into bounded episodes and detect completion, approval, artifact production, test/verification evidence, unresolved blockers, abandonment, and correction loops. Report recurrent conditions associated with stronger outcomes; label these as associations, not causal findings.
6. **Contradictions and evolution:** connect support and contradiction evidence across time, preserving change points and scope boundaries instead of flattening them into a single timeless preference.

The first release may use transparent deterministic heuristics for all six families. Every claim must expose counts and evidence locators so later semantic/LLM classifiers can be evaluated against it without replacing the raw evidence layer.

## Tangible outputs

`dgym corpus inventory`

- sources, availability, sizes, date ranges, import status, actual counts, overlaps, and missing-history gaps

`dgym corpus import`

- idempotent import of cataloged sources, with source-level progress and failure isolation

`dgym corpus analyze`

- run versioned deterministic derivations over newly imported data

`dgym corpus audit`

- foreign keys, duplicate identities, orphan rows, source coverage, scrub counters, migration state, and rerun determinism

`dgym corpus search QUERY`

- local FTS search with provider/session/date filters and source locators

`dgym profile build`

- create/update evidence-backed profile claims without auto-promoting them

`dgym profile report --out ...`

- private Markdown and executive HTML reports covering corpus coverage, voice, opinions, corrections, strengths, successful conditions, contradictions, caveats, and evidence appendices

`dgym materialize {sft,dpo,eval}`

- deterministic JSONL views generated from normalized messages/evidence; each row includes warehouse IDs and provenance

## Incremental behavior

Import state is fingerprint-based rather than offset-only. An unchanged artifact is skipped. A changed append-only JSONL source resumes safely with a bounded context prelude or stored parser checkpoint sufficient to reconstruct the immediately preceding assistant and user turns. A truncated or rewritten file is rescanned and canonical IDs prevent duplication. Archive members are reimported only when the archive/member fingerprint changes.

Derivations use an input fingerprint based on extractor version, parameters, and maximum relevant message/update identity. A successful identical run is skipped. Changed extractors create new evidence rows under a new run rather than mutating old evidence.

## Migration and compatibility

1. Back up the database before the first migration using SQLite's online backup API.
2. Create additive corpus/profile tables and set `user_version` transactionally.
3. Snapshot every existing nugget into revision and status-history tables.
4. Keep all existing P0/P1 CLI commands operational.
5. Import recovered P1 event JSONL as legacy correction evidence if present, then make SQLite the authoritative event store.
6. Never delete the recovered P1 files or user data as part of migration.

## Performance targets

- Memory remains bounded for JSONL and archive-member processing; a single large source must not require loading the full multi-gigabyte corpus.
- Commit granularity isolates a bad source without rolling back already completed sources.
- Full import may take minutes, but a no-change rerun should complete in seconds to low minutes and write zero duplicate canonical messages/evidence.
- Search over normalized text must be interactive on the final local corpus.

## Acceptance gates

The release is complete only when all of the following are true:

1. Existing 67 nuggets are unchanged and have initial revision/status lineage.
2. Unit tests first demonstrate and then resolve the P1 append/resume context loss.
3. Synthetic adapter tests cover every source family and overlapping export deduplication.
4. Every accessible audited source is cataloged and either successfully imported or has a specific error.
5. The external-disk manifest-only corpus is visibly excluded from imported totals.
6. Full database audit reports no foreign-key failures, no orphan canonical records, and no duplicate stable identities.
7. A second no-change import and analysis run adds zero canonical messages and zero duplicate signals/claims.
8. Secret-shaped fixtures are scrubbed from normalized text and derived artifacts while provenance remains usable.
9. A Markdown profile evidence ledger and executive HTML report are generated from the populated database.
10. SFT, DPO, and eval materializers emit schema-valid rows with source provenance.
11. The complete test suite passes from a fresh invocation.
12. The production workflow is demonstrated by the building agent as a user in a screen recording embedded after the visual layer in the final Lavish review page.

## Known caveats

- The external-disk audit found manifest evidence for additional WSL history but not the referenced source archive. Those 109 files cannot be mined until the archive or extracted files are recovered.
- Deterministic outcome and style classifiers are transparent and auditable, but they remain approximations. Claims must retain confidence and representative evidence.
- Very large provider exports may contain malformed or provider-internal records. Import must continue at source boundaries and report skipped records rather than concealing them.

