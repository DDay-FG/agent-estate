#!/usr/bin/env bash
# claude-usage-watch.sh — usage-governor watchdog (com.dday.claude-usage-watch).
#
# Plan-usage sources, in preference order:
#   1. REAL harness percentage from the statusline collector state, if the CLI
#      ever ships a usage block in the statusline payload (2.1.209 does NOT —
#      verified empirically 2026-07-14; collector stays armed for upgrades).
#   2. ESTIMATE: cost-USD burn inside the current weekly window (resets Sat
#      15:00 America/Denver) read from the token-dashboard server
#      (http://127.0.0.1:8080/api/overview?since=...), calibrated against the
#      newest OBSERVED mark in marks-main.json. Clearly labeled "est".
#
# Writes ~/.local/state/claude-usage/summary.txt for session bootstrap and
# notifies (throttled 1/2h per severity) at >=85% and >=95%.
# Installed 2026-07-14 (usage governor v1). Rollback: launchctl bootout
# gui/$UID/com.dday.claude-usage-watch; rm plist + scripts + state dir.

set -u
STATE_DIR="$HOME/.local/state/claude-usage"
SUMMARY="$STATE_DIR/summary.txt"
STAMP_DIR="$STATE_DIR/notify-stamps"
mkdir -p "$STATE_DIR" "$STAMP_DIR" 2>/dev/null || exit 0

PY="/opt/homebrew/bin/python3"
[ -x "$PY" ] || PY="$(command -v python3)" || exit 0

OUT="$("$PY" - <<'EOF' 2>"$STATE_DIR/.alerts.$$"
import json, os, sys, glob, time, datetime, urllib.request
from zoneinfo import ZoneInfo

state_dir = os.path.expanduser("~/.local/state/claude-usage")
DASH = "http://127.0.0.1:8080"
lines, alerts = [], []

def pct_walk(obj, path=""):
    if isinstance(obj, dict):
        for k in ("used_percentage", "utilization", "percent_used", "percentage"):
            v = obj.get(k)
            if isinstance(v, (int, float)):
                yield (path or "usage", v, obj.get("resets_at") or obj.get("reset_at"))
        for k, v in obj.items():
            if isinstance(v, (dict, list)):
                yield from pct_walk(v, f"{path}.{k}".strip("."))
    elif isinstance(obj, list):
        for v in obj:
            yield from pct_walk(v, path)

def window_start(now_utc):
    tz = ZoneInfo("America/Denver")
    loc = now_utc.astimezone(tz)
    days_back = (loc.weekday() - 5) % 7  # 5 = Saturday
    cand = (loc - datetime.timedelta(days=days_back)).replace(hour=15, minute=0, second=0, microsecond=0)
    if cand > loc:
        cand -= datetime.timedelta(days=7)
    return cand.astimezone(datetime.timezone.utc), cand

def overview_cost(since_utc, until_utc=None):
    q = f"{DASH}/api/overview?since={since_utc.strftime('%Y-%m-%dT%H:%M:%SZ')}"
    if until_utc:
        q += f"&until={until_utc.strftime('%Y-%m-%dT%H:%M:%SZ')}"
    with urllib.request.urlopen(q, timeout=6) as r:
        return float(json.load(r).get("cost_usd") or 0.0)

now = datetime.datetime.now(datetime.timezone.utc)

# Lane: main ---------------------------------------------------------------
lane_line = None
# 1) real harness pct, if the statusline payload ever carries it
try:
    with open(os.path.join(state_dir, "state-main.json")) as fh:
        st = json.load(fh)
    buckets = list(pct_walk(st.get("usage") or {}))
    if buckets:
        worst = max(buckets, key=lambda b: b[1])
        lane_line = f"main: {worst[1]:.0f}% ({worst[0]}, harness-reported)"
        if worst[1] >= 95: alerts.append(("crit", "main", worst[1]))
        elif worst[1] >= 85: alerts.append(("warn", "main", worst[1]))
except Exception:
    pass
# 2) calibrated estimate from token-dashboard cost
if lane_line is None:
    try:
        with open(os.path.join(state_dir, "marks-main.json")) as fh:
            mdoc = json.load(fh)
        marks = mdoc["marks"]
        acct = (mdoc.get("account") or "").split("@")[0]
        tag = f"main({acct})" if acct else "main"
        ws_utc, ws_loc = window_start(now)
        if not marks:
            lane_line = f"{tag}: unmarked this window — add a UI mark when /status shows one"
        else:
            mark = max(marks, key=lambda m: m["observed_at"])
            mark_t = datetime.datetime.fromisoformat(mark["observed_at"].replace("Z", "+00:00"))
            if mark_t < ws_utc:
                lane_line = f"{tag}: unmeasured this window (last mark predates reset — add a fresh UI mark)"
            else:
                cost_at_mark = overview_cost(ws_utc, mark_t)
                cost_now = overview_cost(ws_utc)
                if cost_at_mark <= 0 or mark["pct"] <= 0:
                    lane_line = f"{tag}: est unavailable (no burn recorded at mark time)"
                else:
                    cap = cost_at_mark / (mark["pct"] / 100.0)
                    est = min(100.0, cost_now / cap * 100.0)
                    reset_local = (ws_loc + datetime.timedelta(days=7)).strftime("%a %H:%M %Z")
                    lane_line = f"{tag}: est {est:.0f}% of weekly (cost-calibrated vs {mark['pct']}% mark; resets {reset_local})"
                    if est >= 95: alerts.append(("crit", "main", est))
                    elif est >= 85: alerts.append(("warn", "main", est))
    except Exception as e:
        lane_line = f"main: meter unavailable ({type(e).__name__} — dashboard down or no marks)"
lines.append(lane_line)

# Lane: alt ----------------------------------------------------------------
alt_state = os.path.join(state_dir, "state-alt.json")
alt_line = None
try:
    with open(os.path.join(state_dir, "marks-alt.json")) as fh:
        adoc = json.load(fh)
    ws_utc, ws_loc = window_start(now)
    cur = {}
    for m in sorted(adoc.get("marks") or [], key=lambda m: m["observed_at"]):
        t = datetime.datetime.fromisoformat(m["observed_at"].replace("Z", "+00:00"))
        if t >= ws_utc:
            cur[m.get("meter", "weekly")] = m
    if cur:
        acct = (adoc.get("account") or "").split("@")[0]
        tag = f"alt({acct})" if acct else "alt"
        parts = [f"{k.replace('_', '-')} {v['pct']:.0f}%" for k, v in cur.items()]
        reset_local = (ws_loc + datetime.timedelta(days=7)).strftime("%a %H:%M %Z")
        alt_line = f"{tag}: observed {', '.join(parts)} (UI marks; resets {reset_local})"
        am = cur.get("all_models")
        if am and am["pct"] >= 95: alerts.append(("crit", "alt", am["pct"]))
        elif am and am["pct"] >= 85: alerts.append(("warn", "alt", am["pct"]))
except Exception:
    pass
if alt_line is None:
    alt_line = "alt: sessions observed (no marks this window)" if os.path.exists(alt_state) else "alt: logged out / unused this window"
lines.append(alt_line)

print(" · ".join(lines))
for sev, lane, pct in alerts:
    print(f"ALERT\t{sev}\t{lane}\t{pct:.0f}", file=sys.stderr)
EOF
)" || { rm -f "$STATE_DIR/.alerts.$$"; exit 0; }

printf '%s\n' "$OUT" > "$SUMMARY" 2>/dev/null

while IFS=$'\t' read -r tag sev lane pct; do
  [ "$tag" = "ALERT" ] || continue
  stamp="$STAMP_DIR/$lane-$sev"
  if [ -z "$(find "$stamp" -mmin -120 2>/dev/null)" ]; then
    title="Claude usage ~${pct}% — $lane lane"
    body="Weekly limit nearly consumed. Route new heavy waves to the lane with headroom (claude-lane) or another pool, or defer."
    [ "$sev" = "crit" ] && body="CRITICAL: ~${pct}% used. Stop discretionary fleets on this lane now. $body"
    /usr/bin/osascript -e "display notification \"$body\" with title \"$title\"" >/dev/null 2>&1
    touch "$stamp"
  fi
done < "$STATE_DIR/.alerts.$$"
rm -f "$STATE_DIR/.alerts.$$"
exit 0
