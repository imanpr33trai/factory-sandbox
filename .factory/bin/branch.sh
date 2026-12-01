#!/usr/bin/env bash
# Create a clean factory/issue-N-slug branch from the default branch. Prints the branch name.
# On a resumed run (FACTORY_RESUME=1) an existing local branch is reused so interrupted work is not lost.
source "$(dirname "$0")/lib.sh"
n="${1:?issue number}"
title="$(gh issue view "$n" --json title -q .title)"
base="$(default_branch)"; b="factory/issue-$n-$(slug "$title")"
if [ "${FACTORY_RESUME:-0}" = 1 ] && git rev-parse --verify -q "refs/heads/$b" >/dev/null; then
  run git checkout -q "$b" >&2
else
  run git fetch -q origin "$base"
  run git checkout -q --no-track -B "$b" "origin/$base" >&2
fi
echo "$b"
