# usage-governor

Passive plan-usage governor for Claude Code across two account lanes (main = ~/.claude, alt = ~/.claude-alt).
`claude-usage-collect.sh` receives statusline JSON on every render and writes per-lane state atomically.
`claude-usage-watch.sh` summarizes weekly-window usage — harness-reported percentage when available,
otherwise a cost-calibrated estimate — and sends throttled desktop notifications at 85% and 95%.
`claude-lane main|alt|auto` launches Claude Code on the lane with the most headroom.
State lives under ~/.local/state/claude-usage/; every failure path is silent by design.
