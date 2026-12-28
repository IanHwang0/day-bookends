#!/bin/bash
# Stop hook: if Swift code changed and the check fails, send Claude back to fix it (once).
input=$(cat)
echo "$input" | grep -q '"stop_hook_active": *true' && exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 0
[ -n "$(git status --porcelain -- DayBookends NotchApp)" ] || exit 0
bash scripts/check.sh >&2 && exit 0
echo "Check failed. Fix it, then update PROGRESS.md." >&2
exit 2
