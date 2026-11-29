#!/usr/bin/env bash
# The ONLY sanctioned merge path. Enforces CI, review and risk-tier policy.
#  low (and any tier in FACTORY_AUTOMERGE_TIERS): CI green + label review:approved
#  other tiers: CI green + a human GitHub approval (reviewDecision=APPROVED)
source "$(dirname "$0")/lib.sh"
pr="${1:?pr number}"
info="$(gh pr view "$pr" --json state,isDraft,labels,reviewDecision)"
[ "$(jq -r .state <<<"$info")" = OPEN ] || { log "PR #$pr is not open"; exit 1; }
labels="$(jq -r '.labels[].name' <<<"$info")"
tier="$(grep -m1 '^risk:' <<<"$labels" | cut -d: -f2 || true)"
[ -n "$tier" ] || tier="$("$BIN/classify-risk.sh" "$pr")"
set +e; gh pr checks "$pr" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 0 ] || { log "checks not green for #$pr (gh exit $rc)"; exit 3; }
auto=",${FACTORY_AUTOMERGE_TIERS:-low},"
if [[ "$auto" == *",$tier,"* ]]; then
  grep -qx 'review:approved' <<<"$labels" || { log "#$pr lacks review:approved"; exit 4; }
else
  if [ "$(jq -r .reviewDecision <<<"$info")" != APPROVED ]; then
    "$BIN/set-status.sh" "$pr" needs-human "Risk tier \`$tier\` needs a human approval before merge."
    exit 5
  fi
fi
[ "$(jq -r .isDraft <<<"$info")" = true ] && run gh pr ready "$pr"
run gh pr merge "$pr" --squash --delete-branch
log "merged #$pr (tier $tier)"
