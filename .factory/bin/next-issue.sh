#!/usr/bin/env bash
# Print the next buildable issue number (bugs first, oldest first, dependencies closed). Empty = no work.
# usage: next-issue.sh [bug|feature|any]
source "$(dirname "$0")/lib.sh"
kind="${1:-any}"
cands="$(gh issue list --state open --label status:ready --limit 50 --json number,createdAt,labels,body)"
f='map(. + {bug: any(.labels[]; .name=="type:bug")})'
case "$kind" in bug) f+=' | map(select(.bug))';; feature) f+=' | map(select(.bug|not))';; esac
f+=' | sort_by([(.bug|not), .createdAt]) | .[]'
jq -c "$f" <<<"$cands" | while IFS= read -r row; do
  n="$(jq -r .number <<<"$row")"; ok=1
  for d in $(jq -r '.body // ""' <<<"$row" | grep -oiE 'depends on #[0-9]+' | grep -oE '[0-9]+' || true); do
    [ "$(gh issue view "$d" --json state -q .state)" = CLOSED ] || ok=0
  done
  if [ "$ok" = 1 ]; then echo "$n"; break; fi
done
exit 0
