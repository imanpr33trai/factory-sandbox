#!/usr/bin/env bash
# The ONLY sanctioned merge path. Enforces CI, review and risk-tier policy.
# Exit codes (the shepherd acts on these; only 3 and 7 need a fix, 6 just means "wait"):
#   0 merged          1 PR is not open
#   3 CI failing      4 reviewer has not approved yet       5 human approval required (PR labeled needs-human)
#   6 CI still running (not an error)                       7 no CI checks found / unreadable
# Policy: low (and any tier in FACTORY_AUTOMERGE_TIERS) needs CI green + label review:approved; other tiers need a
# human GitHub approval. Checks from the factory's own workflows (FACTORY_IGNORE_CHECKS, default ^factory-, matched
# against check name or workflow) are ignored: otherwise the shepherd would wait for its own running job forever.
# FACTORY_REQUIRE_CHECKS=0 allows merging when a repo has no CI at all.
source "$(dirname "$0")/lib.sh"
pr="${1:?pr number}"
info="$(gh pr view "$pr" --json state,isDraft,labels,reviewDecision)"
[ "$(jq -r .state <<<"$info")" = OPEN ] || { log "PR #$pr is not open"; exit 1; }
labels="$(jq -r '.labels[].name' <<<"$info")"
tier="$(grep -m1 '^risk:' <<<"$labels" | cut -d: -f2 || true)"
[ -n "$tier" ] || tier="$("$BIN/classify-risk.sh" "$pr")"

# --- CI: judged by the bucket of each check, never by gh's exit code (1 = failing and 8 = pending are normal states)
ignore="${FACTORY_IGNORE_CHECKS:-^factory-}"
err="$(mktemp)"; trap 'rm -f "$err"' EXIT
set +e; raw="$(gh pr checks "$pr" --json name,bucket,workflow 2>"$err")"; set -e
if [ -z "$raw" ] && grep -qiE 'not accessible|scope|403|401|permission' "$err"; then
  log "cannot read CI checks for #$pr: the token needs Checks: read and Commit statuses: read ($(head -c 160 "$err"))"; exit 7
fi
checks="$(jq -c --arg re "$ignore" '[.[]? | select(((.workflow // "") | test($re) | not) and ((.name // "") | test($re) | not))]' <<<"${raw:-[]}" 2>/dev/null || echo '[]')"
failing="$(jq -r '[.[] | select(.bucket=="fail" or .bucket=="cancel") | .name] | join(", ")' <<<"$checks")"
pending="$(jq -r '[.[] | select(.bucket=="pending") | .name] | join(", ")' <<<"$checks")"
total="$(jq '[.[] | select(.bucket != "skipping")] | length' <<<"$checks")"
[ -z "$failing" ] || { log "CI failing on #$pr: $failing"; exit 3; }
[ -z "$pending" ] || { log "CI still running on #$pr: $pending (wait; this is not a failure)"; exit 6; }
if [ "$total" -eq 0 ] && [ "${FACTORY_REQUIRE_CHECKS:-1}" = 1 ]; then
  log "no CI checks found for #$pr (factory workflows are ignored). Add a CI workflow, or set FACTORY_REQUIRE_CHECKS=0"; exit 7
fi

# --- review / risk policy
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
