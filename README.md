# agent-estate

Public slices of a personal agent-infrastructure estate: an empirical study
of my own agent usage, runnable tools extracted from the working
environment, and design documents for systems built or in progress.
Documents are sanitized copies of internal files: private project and vault
slugs, tailnet addresses, and account fragments are replaced with neutral
placeholders. Metrics, dates, and architecture are unchanged.

## Layout

- `study/usage-analysis.md` — behavioral analysis of 17 days of Claude Code
  and Codex usage (113 sessions, 305 MB of JSONL transcripts): volume and
  session shape, tool distribution, model mix, cache behavior, friction
  patterns, and the cross-tool builder/reviewer split.
- `tools/orchestrate-worktrees/` — Node script that expands a plan.json into
  one git worktree, branch, and tmux pane per worker, with per-worker
  task/handoff/status files. Dry run by default.
- `tools/voice-stack/` — always-on local MLX speech-to-text service with an
  OpenAI-compatible transcription endpoint, chunked long-audio handling, and
  a memory circuit breaker. Includes a launchd template.
- `tools/usage-governor/` — shell scripts that collect Claude Code plan
  usage per account lane, summarize the weekly window, and launch new
  sessions on the lane with headroom.
- `designs/hermes-design.md` — always-on, multi-surface personal agent:
  topology, model-lane router policy, message flow, deploy design.
- `designs/memory-os.md` — shared agent memory plane: two local sidecar
  services (Hindsight, Honcho) with wiring for three agent harnesses.
- `designs/gym-warehouse-spec.md` — SQLite warehouse design for historical
  agent-conversation corpora: provenance, deterministic identity, evidence
  and profile-claim lineage.

## Status

More is being extracted from the estate; directories will grow as pieces
are cleaned for publication.
