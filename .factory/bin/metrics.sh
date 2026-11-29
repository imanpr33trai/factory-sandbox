#!/usr/bin/env bash
# Print factory metrics as markdown. usage: metrics.sh [days=7]
source "$(dirname "$0")/lib.sh"
days="${1:-7}"
since="$(date -u -d "$days days ago" +%F 2>/dev/null || date -u -v-"$days"d +%F)"
merged="$(gh pr list --state merged --limit 200 --search "merged:>=$since" --json number,createdAt,mergedAt,headRefName)"
total="$(jq length <<<"$merged")"
auto="$(jq '[.[] | select(.headRefName | startswith("factory/"))] | length' <<<"$merged")"
median="$(jq -r '[.[] | ((.mergedAt|fromdate) - (.createdAt|fromdate)) / 60] | sort | if length==0 then 0 else .[(length/2|floor)] end | floor' <<<"$merged")"
pct=0; [ "$total" -gt 0 ] && pct=$(( auto * 100 / total ))
echo "## Factory metrics (last $days days, since $since)"; echo
echo "| Metric | Value |"; echo "|---|---|"
echo "| PRs merged | $total |"
echo "| Agent-authored (factory/*) | $auto ($pct%) |"
echo "| Median PR open to merge | ${median} min |"
for l in status:ready status:in-progress status:in-review status:blocked status:needs-human; do
  echo "| Open issues \`$l\` | $(gh issue list --state open --label "$l" --json number -q length) |"
done
