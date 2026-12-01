#!/usr/bin/env bash
# Claim an issue for the current agent engine. Exits 1 if someone else holds it.
# A retry of the same engine after an interrupted attempt (FACTORY_RESUME=1, set by engine.sh) resumes instead.
source "$(dirname "$0")/lib.sh"
n="${1:?issue number}"; agent="${FACTORY_AGENT:-unknown}"
labels="$("$BIN/labels.sh" list "$n")"
if grep -qx 'status:in-progress' <<<"$labels"; then
  if [ "${FACTORY_RESUME:-0}" = 1 ] && grep -qx "agent:$agent" <<<"$labels"; then
    log "#$n: resuming after an interrupted attempt"; exit 0
  fi
  log "#$n already claimed"; exit 1
fi
"$BIN/labels.sh" rm "$n" status:ready
"$BIN/labels.sh" add "$n" "status:in-progress,agent:$agent"
run gh issue comment "$n" --body "Claimed by the \`$agent\` agent."
