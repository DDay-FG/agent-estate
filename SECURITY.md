# Security Policy

## Trust Boundaries

The utilities in `tools/` run locally with the privileges of the invoking OS user. Review the boundaries below before executing scripts against untrusted repositories, plan files, or audio inputs.

### Worktree and tmux Orchestration

`tools/orchestrate-worktrees/orchestrate-worktrees.js` runs in dry-run mode by default and prints the planned `git` and `tmux` commands as JSON without modifying disk state. Passing `--execute` creates git worktrees and sends the configured `launcherCommand` string to each tmux pane. Inspect any third-party `plan.json` file before passing `--execute`.

### Usage Governor and Keychain Lookups

`tools/usage-governor/claude-lane` selects between `~/.claude` and `~/.claude-alt` and checks whether a macOS Keychain item exists using `/usr/bin/security find-generic-password` without printing secret values. Replace the `XXXXXXXX` placeholder with your own Keychain suffix locally. `tools/usage-governor/claude-usage-watch.sh` queries only `http://127.0.0.1:8080` and writes plain status summaries under `~/.local/state/claude-usage/`.

### Local MLX Speech-to-Text Service

`tools/voice-stack/stt_service.py` binds to `127.0.0.1:8990` by default and accepts multipart audio uploads into temporary files that are unlinked immediately after transcription. Keep the service bound to loopback unless protected by an authenticated tunnel.

### Design Documents

All design documents under `designs/` and empirical summaries under `study/` are sanitized copies with private project slugs, hostnames, tailnet addresses, and account identifiers replaced by neutral placeholders.

## Reporting a Vulnerability

Report security issues privately via GitHub Security Advisories on this repository. Include reproduction steps, OS and runtime versions, and the relevant command output.
