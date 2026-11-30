# agent-estate

Public slices of Darrell Day's local-first AI agent infrastructure built at [TenFour Labs](https://tenfourlabs.ai/). Each slice comes directly from a working macOS and Linux multi-agent environment: an empirical study of live Claude Code and Codex usage, standalone tools extracted for worktree orchestration, speech-to-text, and account-lane governance, and system design specifications.

Documents in `study/` and `designs/` are sanitized copies of internal notes. Private project slugs, vault names, hostnames, tailnet addresses, and account identifiers are replaced with neutral placeholders, while dates, metrics, and architecture remain unchanged.

## Contents

| Path | Kind | Summary |
| --- | --- | --- |
| [`study/usage-analysis.md`](study/usage-analysis.md) | Study | Behavioral analysis of 17 active days of Claude Code and Codex usage (113 sessions, 357 JSONL files, 305 MB): session length distribution, tool mix, model shares, cache hit rates, compaction storms, and builder/reviewer division of labor. |
| [`tools/orchestrate-worktrees/`](tools/orchestrate-worktrees/) | Node.js | Expands a `plan.json` into one git worktree, branch, and tmux pane per worker, with per-worker task, handoff, and status files plus rollback on failure. Dry-run by default. |
| [`tools/voice-stack/`](tools/voice-stack/) | Python (MLX, FastAPI) | Always-on local Apple Silicon speech-to-text service on `127.0.0.1:8990` with Parakeet English routing, lazy Whisper multilingual fallback, 30-second chunking, OpenAI-compatible `/v1/audio/transcriptions`, and a memory circuit breaker. |
| [`tools/usage-governor/`](tools/usage-governor/) | POSIX sh, Bash | Passive Claude Code usage collector, weekly-window estimator with desktop alerts at 85% and 95%, and `claude-lane` launcher for routing across two account lanes. |
| [`designs/hermes-design.md`](designs/hermes-design.md) | Design | Always-on, voice-enabled, multi-surface personal agent topology, model-lane router policy, fail-closed channel adapters, and systemd deployment layout. |
| [`designs/memory-os.md`](designs/memory-os.md) | Design | Shared local agent memory plane running Hindsight and Honcho sidecars over loopback and tailnet, wired into Claude Code, Codex, and Hermes. |
| [`designs/gym-warehouse-spec.md`](designs/gym-warehouse-spec.md) | Design | Local SQLite evidence warehouse for historical ChatGPT, Claude, and Codex conversation corpora with deterministic identity, secret scrubbing, and provenance-linked SFT/DPO/eval exports. |

## Quick Verification

Verify script syntax locally without starting background daemons or creating worktrees:

```sh
node --check tools/orchestrate-worktrees/orchestrate-worktrees.js \
  tools/orchestrate-worktrees/lib/tmux-worktree-orchestrator.js
bash -n tools/usage-governor/claude-lane \
  tools/usage-governor/claude-usage-collect.sh \
  tools/usage-governor/claude-usage-watch.sh
python3 -m py_compile tools/voice-stack/stt_runtime.py tools/voice-stack/stt_service.py
```

## Related Repositories

Standalone projects extracted from the same local-first agent stack:

- [`teamup`](https://github.com/DDay-FG/teamup): zero-dependency Python CLI for cross-lab agent invocations (`codex`, `claude`, `agy`), kernel checkout locks, read-only mutation detection, and a shared SQLite review board.
- [`trace-companion`](https://github.com/DDay-FG/trace-companion): macOS frosted-glass companion and unified chronological timeline for live AI reasoning traces across five coding harnesses.
- [`wut`](https://github.com/DDay-FG/wut): native macOS Question Island, CLI, and MCP server routing interactive prompts across coding agents.

## License

MIT. See [LICENSE](LICENSE).
