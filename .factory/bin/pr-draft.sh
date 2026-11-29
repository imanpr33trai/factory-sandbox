#!/usr/bin/env bash
# Push the current factory/* branch and open a DRAFT PR that closes the issue.
# usage: pr-draft.sh <issue> [summary-file]
source "$(dirname "$0")/lib.sh"
n="${1:?issue number}"; summary="${2:-}"
branch="$(git branch --show-current)"
[[ "$branch" == factory/* ]] || { log "run from a factory/* branch (got '$branch')"; exit 1; }
base="$(default_branch)"
git log "origin/$base..HEAD" --oneline | grep -q . || { log "no commits to open a PR for"; exit 1; }
title="$(gh issue view "$n" --json title -q .title)"
types="$(gh issue view "$n" --json labels | jq -r '[.labels[].name | select(startswith("type:"))] | join(",")')"
run git push -u origin "$branch"
existing="$(gh pr list --head "$branch" --state open --json number -q '.[0].number // empty')"
if [ -n "$existing" ]; then echo "$existing"; exit 0; fi
body="$(mktemp)"
{
  echo "Closes #$n"; echo
  if [ -n "$summary" ] && [ -f "$summary" ]; then cat "$summary"; else echo "_No summary provided._"; fi
  echo; echo "---"
  echo "Opened as a draft by the \`${FACTORY_AGENT:-agent}\` agent. Risk tier is assigned automatically."
} > "$body"
args=(--draft --base "$base" --head "$branch" --title "$title" --body-file "$body")
[ -n "$types" ] && args+=(--label "$types")
run gh pr create "${args[@]}"
"$BIN/set-status.sh" "$n" in-review
