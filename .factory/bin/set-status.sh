#!/usr/bin/env bash
# Move an issue or PR to one status:* label (removes the others), optionally commenting.
# usage: set-status.sh <number> <ready|in-progress|in-review|blocked|needs-human|stale> ["comment"]
source "$(dirname "$0")/lib.sh"
n="${1:?number}"; status="${2:?status}"; msg="${3:-}"
cur="$(gh issue view "$n" --json labels | jq -r --arg s "status:$status" '[.labels[].name | select(startswith("status:") and . != $s)] | join(",")')"
args=(--add-label "status:$status")
[ -n "$cur" ] && args+=(--remove-label "$cur")
run gh issue edit "$n" "${args[@]}"
[ -n "$msg" ] && run gh issue comment "$n" --body "$msg"
exit 0
