# orchestrate-worktrees

Expands a plan.json into parallel worker environments: one git worktree,
branch, and tmux pane per worker, plus per-worker task, handoff, and status
files in a coordination directory. Launcher commands support placeholders:
{worker_name} {worker_slug} {session_name} {repo_root} {worktree_path}
{branch_name} {task_file} {handoff_file} {status_file}.

Usage: `node orchestrate-worktrees.js <plan.json> [--execute | --write-only]`
Dry run is the default: no flags prints the full plan as JSON and changes nothing. `--write-only` writes coordination files; `--execute` creates worktrees and the tmux session.
