# Hermes — Design

Always-on, voice-enabled, multi-model, multi-modal personal agent for dday.
This is second-generation Hermes; it shares zero code or config with the
gen-1 daemon at `~/.hermes`, openclaw, or claw-vm. Those are legacy and stay
untouched until cutover.

## Why gen-1 died (and the countermeasure)

Gen-1 Hermes ran fine as a daemon but never entered the daily attention loop: last
interactive use 2026-06-09, phone channels were one-time Discord tests. The
failure was surface placement, not capability. Gen-2 therefore ships three
surfaces that sit where attention already lives:

1. **Desk**: a tmux session on the anchor, attached from the Mac via `hermes`
   (same motion as every dmux pane dday opens 40x/day).
2. **Phone**: Telegram bot — text, asynchronous voice notes, images, files, all
   in the app he already checks. ntfy push for agent-initiated alerts.
3. **Company chat**: Discord bot — text in one fixed guild and explicitly
   allowlisted channels for Darrell's single user ID, with mention required.
   DMs, bot/webhook traffic, files, slash/admin operations, and voice are
   deliberately absent.

## Topology

- **Anchor** — `fg-backstage` (Arch Linux, Ryzen 9 5900X 24t, 64 GB, RTX 3080
  10 GB, 1.1 TB free, sleep/suspend masked, Tailscale + sshd + Docker + Ollama
  already running). Hosts: agent daemon, channel adapters, voice pipeline,
  memory workspace. Reached from Mac via `ssh fg-backstage` (Tailscale
  userspace ProxyCommand, already configured).
- **Satellite** — MacBook Pro (Apple Silicon, MLX, opensuperwhisper). Rich
  client: dmux/terminal attach, desk dictation, and a second executor when
  awake. No new always-on daemons on the Mac — the laptop is allowed to sleep.
- **Phone** — Telegram + ntfy apps; also SSH (Blink/Termius) into the same
  tmux surface when a terminal is wanted.

## Components

| Component | Where | What |
|---|---|---|
| `core/agent.py` | anchor | Per-chat scheduler, routing, controls, and progressive filesystem bus |
| `core/codex_app_server.py` | anchor | Persistent stdio JSON-RPC client for Codex threads, turns, deltas, steering, and interruption |
| `core/telemetry.py` | anchor | Content-free append-only latency event log |
| `core/router.yaml` | anchor | Task-class → model lane policy |
| `channels/telegram_adapter.py` | anchor | Long-poll bot: text/voice/image in, text/voice out |
| `channels/discord_adapter.py` | anchor | Fail-closed guild text adapter over the same inbox/outbox |
| `channels/ntfy.py` | anchor | Push notifications agent→phone, heartbeat alerts |
| `voice/stt.py`, `voice/tts.py` | anchor | faster-whisper (CUDA) + Kokoro on the 3080 |
| `deploy/systemd/*.service` | anchor | hermes-agent, hermes-telegram, heartbeat timer; user units + linger |
| `deploy/mac/hermes` | Mac | zsh client: `hermes` (attach), `hermes ask "..."` (one-shot) |

## Model lanes (router policy)

- **Daily-driver brain**: `gpt-5.6-sol` through one persistent Codex app-server
  using ChatGPT OAuth. Ordinary turns start at low; an auditable two-signal
  task-shape policy may promote to medium, never to another model.
- **Explicit high/deep lanes**: `!high` selects Sol/high for one turn. `!deep`
  remains Darrell's explicit permission gate for Claude Fable and is never
  selected automatically.
- **Routine lanes**: `!r` and `!fast` use Claude; `!codex` keeps an explicit
  Codex executor route.
- **Fast/cheap lane**: Groq / Cerebras keys (carried over from Hermes .env by
  dday at cutover — agents do not read that file).
- **Local/offline lane**: Ollama on the 3080 (already serving).
- **Realtime voice lane**: pending frontier-stack-scout findings on the newest
  OpenAI/Anthropic realtime models; wired as its own lane so it can be swapped
  without touching the core.

Per-chat `/reasoning auto|low|medium|high` overrides the automatic effort
choice. Provider errors surface; they do not trigger hidden model switching.

## Message flow

Telegram/Discord/desk → durable inbox (one JSON file per message) → bounded
per-chat scheduler → persistent Codex app-server thread or explicit alternate
lane → progressive/final outbox events → originating adapter edits a tracked
placeholder. Different chats can run concurrently; one chat remains ordered.
`/stop` interrupts and `/steer` appends to the active Codex turn. Voice notes:
ogg/opus → faster-whisper transcript → inbox tagged `voice`; final replies to
voice retain Kokoro audio plus text.

## Memory

Git-backed workspace on the anchor: `~/hermes-workspace/` with MEMORY.md
(durable facts), DIARY/ (append-only daily), TASKS.md. The agent reads
MEMORY.md every turn and may write it. Nightly commit via the heartbeat timer.

## Always-on guarantees

- systemd user units with `Restart=always` + `loginctl enable-linger dday`.
- Heartbeat timer: liveness file + ntfy alert if the agent loop stalls.
- Box-level: sleep targets already masked. Remaining physical risk: power
  loss / manual shutdown — recommend BIOS "restore on AC power" (user-owned,
  needs physical access). Mac never in the critical path.

## Security

- No inbound ports: Telegram long-polling outbound; ssh only via Tailscale.
- Telegram adapter hard-allowlists dday's user ID; everything else dropped.
- Discord adapter requires a fixed guild, nonempty channel allowlist, and
  Darrell's single user ID; rejects DMs/bots/webhooks and unexpected guilds;
  caps direct text at 16 KiB; and disables all outbound mentions. Multi-user
  company access requires a separate constrained brain lane.
- Secrets in `~/.config/hermes/env` (0600), never in the repo.
- claw-vm and ~/.hermes untouched; cutover (disable hermes gateway launchd,
  claw-vm disposition) is a user-confirmed step at the end.

## Phasing

- **P0 (this build)**: anchor bootstrap, agent core + router, Telegram + ntfy,
  GPU voice round-trip, Mac `hermes` client, systemd + heartbeat, E2E.
  User-owned steps staged, not blocking: bot token paste, setup-token auth,
  BIOS power setting.
- **P1**: realtime speech-to-speech lane per scout findings; wake-word on Mac;
  proactive routines (morning brief, watchers).
- **P2**: multi-agent fan-out on the anchor; Mac-as-executor when awake.
