#!/usr/bin/env bash
# Deterministic risk tier for a PR from risk-tiers.tsv (first match per file wins; highest tier wins).
# Also bumps the tier for large diffs. Applies label risk:<tier>. Prints the tier.
source "$(dirname "$0")/lib.sh"
pr="${1:?pr number}"
rank() { case "$1" in low) echo 0;; medium) echo 1;; *) echo 2;; esac; }
tier=low
bump() { if [ "$(rank "$1")" -gt "$(rank "$tier")" ]; then tier="$1"; fi; }
files="$(gh pr diff "$pr" --name-only)"
lines="$(gh pr view "$pr" --json additions,deletions -q '.additions + .deletions')"
while IFS= read -r f; do
  [ -z "$f" ] && continue
  t=medium
  while IFS=$'\t' read -r name regex; do
    { [ -z "${name:-}" ] || [[ "$name" == \#* ]]; } && continue
    if [[ "$f" =~ $regex ]]; then t="$name"; break; fi
  done < "$FACTORY_DIR/risk-tiers.tsv"
  bump "$t"
done <<<"$files"
[ "${lines:-0}" -gt 600 ] && bump medium
[ "${lines:-0}" -gt 1500 ] && bump high
cur="$(gh pr view "$pr" --json labels -q '[.labels[].name | select(startswith("risk:") and . != "risk:'"$tier"'")] | join(",")')"
args=(--add-label "risk:$tier"); [ -n "$cur" ] && args+=(--remove-label "$cur")
run gh pr edit "$pr" "${args[@]}"
echo "$tier"
