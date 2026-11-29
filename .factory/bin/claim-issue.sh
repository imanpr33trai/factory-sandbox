#!/usr/bin/env bash
# Claim an issue for the current agent engine. Exits 1 if already claimed.
source "$(dirname "$0")/lib.sh"
n="${1:?issue number}"; agent="${FACTORY_AGENT:-unknown}"
if gh issue view "$n" --json labels -q '.labels[].name' | grep -qx 'status:in-progress'; then
  log "#$n already claimed"; exit 1
fi
run gh issue edit "$n" --remove-label status:ready --add-label "status:in-progress,agent:$agent"
run gh issue comment "$n" --body "Claimed by the \`$agent\` agent."
