#!/bin/bash
# Secret scan, then both Swift test suites at the same time.
cd "$(dirname "$0")/.." || exit 1
bad=0
fail() { echo "FAIL: $1"; bad=1; }

# File names only: never print a possible secret.
pattern='(sk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY)'
hits=$(git grep -lIE --untracked -e "$pattern" -- . ':!scripts/check.sh')
[ -z "$hits" ] || fail "possible secret in: $hits"
envs=$(git ls-files --cached --others --exclude-standard | grep -E '(^|/)\.env|\.(pem|key|p12|p8)$')
[ -z "$envs" ] || fail "secret file not ignored: $envs"

logs=$(mktemp -d) || exit 1
trap 'rm -rf "$logs"' EXIT
DayBookends/scripts/test.sh >"$logs/DayBookends" 2>&1 & a=$!
NotchApp/scripts/test.sh >"$logs/NotchApp" 2>&1 & b=$!
wait $a || { grep -E 'error:|✘' "$logs/DayBookends" | head -20; fail "DayBookends tests"; }
wait $b || { grep -E 'error:|✘' "$logs/NotchApp" | head -20; fail "NotchApp tests"; }
grep -hE 'Test run with' "$logs/DayBookends" "$logs/NotchApp"

[ $bad = 0 ] && echo "check passed"
exit $bad
