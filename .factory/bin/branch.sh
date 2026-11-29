#!/usr/bin/env bash
# Create a clean factory/issue-N-slug branch from the default branch. Prints the branch name.
source "$(dirname "$0")/lib.sh"
n="${1:?issue number}"
title="$(gh issue view "$n" --json title -q .title)"
base="$(default_branch)"; b="factory/issue-$n-$(slug "$title")"
run git fetch -q origin "$base"
run git checkout -q --no-track -B "$b" "origin/$base" >&2
echo "$b"
