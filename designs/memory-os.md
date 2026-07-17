# memory-os — shared agent memory plane (sidecars)

Stood up 2026-07-12. This is the **cold-plane sidecar slice** of the Memory OS
v3 spec (`~/Desktop/forAgents/memory_os_v3_agent_native_spec_and_runbook.md`):
two long-running local services that hold **curated, derived memories** shared
by every agent on the machine — Claude Code, Codex, and (over the tailnet)
Hermes on fg-backstage. The full v3 build (gateway, Tantivy, provenance
sidecars, ClickHouse, Dagster) remains future work; nothing here blocks it.

## Services

| Service | Endpoint | What it holds |
|---|---|---|
| **Hindsight** (vectorize-io, MIT) | `http://localhost:8888` (REST + MCP at `/mcp/`), dashboard `:9999` | What agents *know*: world facts, episodic experiences, reflected mental models. Graph + temporal + semantic recall. |
| **Honcho** (Plastic Labs, AGPL) | `http://localhost:8000` (REST, v3 API) | Who peers *are*: user/agent modeling, theory-of-mind representations, dialectic Q&A ("what does Darrell prefer?"). |

Both run fully local: LLM = `gemma3:12b` via host ollama
(`http://host.docker.internal:11434/v1`), Honcho embeddings =
`nomic-embed-text` (768-dim, pgvector), Hindsight embeddings = built-in local
BGE. Zero external API spend; to upgrade extraction quality, swap
`honcho-config.toml` model blocks / hindsight env to a cloud provider.

## Operate (native — the live deployment)

Both services run as **launchd user agents** (RunAtLoad + KeepAlive):

```bash
launchctl list | grep com.dday                     # status
curl -s localhost:8888/health; curl -s localhost:8000/health
tail -f var/log/hindsight.log var/log/honcho-*.log # logs
launchctl unload ~/Library/LaunchAgents/com.dday.hindsight.plist   # stop one
```

Plumbing: Hindsight = `.venv/bin/hindsight-api` (embedded Postgres "pg0" —
it owns port 5432); Honcho = `vendor/honcho/.venv` uvicorn + deriver against
brew `postgresql@17` on **port 5434** (db `honcho`, pgvector 0.8.5, config at
`vendor/honcho/config.toml`). Requires `brew services start ollama`
(gemma3:12b + nomic-embed-text).

The `docker-compose.yml` here is an equivalent alternative deployment, kept
for portability (unused: Docker Desktop's self-updater was bricked at install
time — see memory `docker-desktop-updater-disabled`).

## The contract (binding, from Memory OS v3 spec)

1. Hindsight receives **curated, QA-approved derived memories only** — stable
   preferences, doctrine, session-continuity summaries, workflow corrections.
2. Honcho may receive direct first-party agent conversation turns so it can model
   Darrell and cross-session continuity. Never send secrets, raw tool output,
   attachments, unredacted exports, or assistant output labeled as user voice.
3. Sidecar answers are **proposals, never authority** — open source files
   before citing or promoting anything they return.
4. They stay **off the agent hot path** — a sidecar outage must never block a
   session.
5. Both services remain local/tailnet-only. Never redirect an agent integration
   to a hosted endpoint without Darrell's explicit approval.

## Conventions

- Honcho: workspace `fg`; peers `darrell`, `claude-code`, `codex`, `hermes`.
  Sessions namespace as `{peer}-{project}`.
- Hindsight: banks `world` (machine/project facts), `experiences`
  (per-agent episodic), `doctrine` (dday standing directives — mirror of
  approved memory files, seeded 2026-07-12).
- Chronicle (`chronicle-packet`, token-dashboard) is a planned **curated
  corpus source**: evidence packets → QA → retain into Hindsight `world` /
  `experiences`. Do not pipe raw packets; the packet consumer contract in the
  chronicle-evidence skill still applies.

## Hermes wiring (fg-backstage anchor)

Services bind 127.0.0.1 only. To expose on the tailnet (dday-gated):

```bash
tailscale serve --bg --tcp=18888 tcp://127.0.0.1:8888   # hindsight
tailscale serve --bg --tcp=18000 tcp://127.0.0.1:8000   # honcho
```

The deployed `hermes-agent.service` sets `HONCHO_BASE_URL` and `HINDSIGHT_BASE_URL`
to the anchor's tailnet address (ports 18000 and 18888), peer `hermes`,
workspace `fg`. `~/hermes/core/memory.py` recalls both stores for private turns,
recalls only Hindsight doctrine in Discord, and writes direct Telegram exchanges
to Honcho. All calls are bounded and fail open.

## Codex wiring (local, automatic)

- `@honcho-ai/codex-honcho` lifecycle hooks capture Codex turns and inject
  Honcho context at session start/resume/compaction. `~/.honcho/config.json`
  points the hooks at local `:8000`, workspace `fg`.
- `scripts/honcho_mcp.py` exposes bounded local Honcho recall over stdio.
- Hindsight's native MCP is registered at `http://127.0.0.1:8888/mcp/`.
- The package's hosted Honcho MCP default is intentionally removed.

New Codex sessions are required after config changes so MCP servers and hooks are
loaded. Existing sessions can still query the REST services directly.

## Claude Code wiring (local, automatic)

- `honcho@honcho` v0.2.5 is enabled at user scope. Its hooks and MCP server use
  the shared `~/.honcho/config.json` host block `claude_code`, workspace `fg`,
  endpoint `http://127.0.0.1:8000`.
- Hindsight's native MCP is enabled at user scope at
  `http://127.0.0.1:8888/mcp/`.
- Claude Code reports both MCP servers connected. A fresh Claude session is
  required after installation for lifecycle hooks to begin capture.
