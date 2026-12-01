#!/usr/bin/env bash
# Move an issue or PR to one status:* label (removes the others), optionally commenting.
# usage: set-status.sh <number> <ready|in-progress|in-review|blocked|needs-human|stale> ["comment"]
source "$(dirname "$0")/lib.sh"
n="${1:?number}"; status="${2:?status}"; msg="${3:-}"
cur="$("$BIN/labels.sh" list "$n" | grep '^status:' | grep -vx "status:$status" | paste -sd, - || true)"
[ -z "$cur" ] || "$BIN/labels.sh" rm "$n" "$cur"
"$BIN/labels.sh" add "$n" "status:$status"
[ -z "$msg" ] || run gh issue comment "$n" --body "$msg"
exit 0
