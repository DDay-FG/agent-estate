#!/usr/bin/env sh
# claude-usage-collect.sh — passive plan-usage collector for the usage governor.
# Fed by statusline-command.sh (full statusline JSON on stdin) on every render.
# Writes per-lane state atomically under ~/.local/state/claude-usage/.
# Must NEVER fail loudly or slow the statusline: all errors are swallowed.
# Installed 2026-07-14 (usage governor v1). Rollback: remove the tee line in
# ~/.claude/statusline-command.sh and this file.

STATE_DIR="$HOME/.local/state/claude-usage"
mkdir -p "$STATE_DIR" 2>/dev/null || exit 0

lane=$(basename "${CLAUDE_CONFIG_DIR:-$HOME/.claude}")
case "$lane" in
  .claude) lane="main" ;;
  .claude-alt) lane="alt" ;;
esac

tmp="$STATE_DIR/.raw.$$"
cat > "$tmp" 2>/dev/null || { rm -f "$tmp"; exit 0; }
[ -s "$tmp" ] || { rm -f "$tmp"; exit 0; }
mv -f "$tmp" "$STATE_DIR/last-input-$lane.json" 2>/dev/null || { rm -f "$tmp"; exit 0; }

# Compact state: tolerate absent fields across CLI versions. The usage object
# key has varied (usage / rate_limit / rate_limit_status) — capture whichever
# exists; the watch script interprets it.
jq -c --arg lane "$lane" --arg at "$(date -u +%FT%TZ)" '{
  lane: $lane,
  observed_at: $at,
  model: (.model.id // .model.display_name // null),
  context_pct: (.context_window.used_percentage // null),
  usage: (.usage // .rate_limit // .rate_limit_status // null),
  cost_usd: (.cost.total_cost_usd // null),
  version: (.version // null)
}' "$STATE_DIR/last-input-$lane.json" > "$STATE_DIR/.state.$$" 2>/dev/null \
  && mv -f "$STATE_DIR/.state.$$" "$STATE_DIR/state-$lane.json" 2>/dev/null
rm -f "$STATE_DIR/.state.$$" 2>/dev/null
exit 0
