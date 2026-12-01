#!/usr/bin/env bash
# "What now?": read-only status check that prints the next best actions with exact commands.
# usage: next-action.sh [--json]
source "$(dirname "$0")/lib.sh"
fmt=text; [ "${1:-}" = "--json" ] && fmt=json
items="$(mktemp)"; trap 'rm -f "$items"' EXIT
add() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$items"; }   # priority id message command
try() { "$@" 2>/dev/null || true; }
nums() { jq -r '[.[].number | "#\(.)"] | join(", ")'; }

has_prio() { awk -F'\t' -v p="$1" '$1==p {f=1} END{exit !f}' "$items"; }
render() {
  if [ "$fmt" = json ]; then
    jq -R -s 'split("\n") | map(select(length>0) | split("\t")) | sort_by(.[0]|tonumber) | map({priority:(.[0]|tonumber), id:.[1], message:.[2], command:.[3]})' < "$items"
    return
  fi
  local p title top
  top="$(awk -F'\t' '$1 <= 3' "$items" | sort -s -t "$(printf '\t')" -k1,1n | head -1)"
  if [ -n "$top" ]; then
    echo; echo "START HERE: $(cut -f3 <<<"$top")"
    [ -n "$(cut -f4 <<<"$top")" ] && echo "    \$ $(cut -f4 <<<"$top")"
  fi
  for p in 0 1 2 3 4; do
    has_prio "$p" || continue
    case "$p" in 0) title="Set up first";; 1) title="Needs you";; 2) title="The factory can do now";; 3) title="Idle";; *) title="Tips";; esac
    echo; echo "== $title"
    awk -F'\t' -v p="$p" '$1==p' "$items" | while IFS=$'\t' read -r _ _ msg cmd; do
      echo "  - $msg"
      if [ -n "$cmd" ]; then echo "      \$ $cmd"; fi
    done
  done
}

if ! gh auth status >/dev/null 2>&1; then add 0 auth "GitHub CLI is not logged in." "gh auth login"; render; exit 0; fi
repo="$(try gh repo view --json nameWithOwner -q .nameWithOwner)"
vars="$(try gh variable list --json name,value)"
var() { jq -r --arg n "$1" '(.[]? | select(.name==$n) | .value) // empty' <<<"${vars:-[]}" 2>/dev/null || true; }
engine="$(var FACTORY_AGENT)"; engine="${engine:-${FACTORY_AGENT:-claude}}"
model="$(var FACTORY_MODEL)"; tiers="$(var FACTORY_AUTOMERGE_TIERS)"; tiers="${tiers:-low}"
enabled="$(var FACTORY_ENABLED)"

# ---- setup checks
labels_have="$(try gh label list --limit 200 --json name -q '.[].name')"
missing=0
while IFS=$'\t' read -r n _; do
  { [ -z "${n:-}" ] || [[ "$n" == \#* ]]; } && continue
  grep -qx "$n" <<<"$labels_have" || missing=$((missing + 1))
done < "$FACTORY_DIR/labels.tsv"
[ "$missing" -gt 0 ] && add 0 labels "$missing factory labels are missing." ".factory/bin/bootstrap-labels.sh"
[ "$enabled" = false ] && add 0 paused "The factory is paused (FACTORY_ENABLED=false). No agent will run." "gh variable set FACTORY_ENABLED --body true"
[ -z "$(var FACTORY_AGENT)" ] && add 0 vars "Repo variables are not set up (engine, auto-merge tiers)." ".factory/bin/init.sh $engine"
have_secrets="$(try gh secret list --json name -q '.[].name')"
grep -qx FACTORY_TOKEN <<<"$have_secrets" || add 0 token "Secret FACTORY_TOKEN is missing, so agent-created PRs will not trigger the next workflow." "gh secret set FACTORY_TOKEN"
case "$engine" in
  claude) any="ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN" ;;
  codex) any="OPENAI_API_KEY" ;;
  *) any="NVIDIA_API_KEY ANTHROPIC_API_KEY OPENAI_API_KEY" ;;
esac
found=0; for s in $any; do grep -qx "$s" <<<"$have_secrets" && found=1; done
[ "$found" = 0 ] && add 0 provider "No provider key secret for engine '$engine' (need one of: $any)." "gh secret set ${any%% *}"
wfs="$(try gh workflow list --json name -q '.[].name')"
grep -qx CI <<<"$wfs" || add 0 ci "No workflow named CI. merge-pr.sh refuses to merge without passing checks." "see FACTORY.md: add a CI workflow that runs lint and tests"
grep -qE '^- (Stack|Install):.*TODO' "$ROOT/AGENTS.md" 2>/dev/null && add 0 agents-md "AGENTS.md still has TODO placeholders for install, lint, test and build commands." "edit the Project section of AGENTS.md"

# ---- work queues
issues="$(try gh issue list --state open --limit 200 --json number,title,labels)"; issues="${issues:-[]}"
prs="$(try gh pr list --state open --limit 100 --json number,title,labels,isDraft,headRefName,reviewDecision)"; prs="${prs:-[]}"
by_label() { jq -c --arg l "$1" '[.[] | select(any(.labels[]?; .name==$l))]' <<<"$2"; }

TIER='def tier: ((.labels | map(.name) | map(select(startswith("risk:"))) | .[0] // "risk:medium") | sub("risk:"; ""));'
hp="$(jq -c --arg t ",$tiers," "$TIER"' [.[] | select(
  any(.labels[]?; .name=="status:needs-human") or
  (any(.labels[]?; .name=="review:approved") and (.reviewDecision != "APPROVED") and (tier as $tr | $t | contains("," + $tr + ",") | not)))]' <<<"$prs")"
c="$(jq length <<<"$hp")"
[ "$c" -gt 0 ] && add 1 human-prs "$c PR(s) need a human decision: $(nums <<<"$hp"). Read the reviewer's comment, then approve or request changes." "gh pr view $(jq -r '.[0].number' <<<"$hp") --web"

nh="$(by_label status:needs-human "$issues")"; c="$(jq length <<<"$nh")"
[ "$c" -gt 0 ] && add 1 human-issues "$c issue(s) are waiting for your answer: $(nums <<<"$nh"). Reply in the comments, then requeue." ".factory/bin/set-status.sh $(jq -r '.[0].number' <<<"$nh") ready"

ideas="$(by_label factory:idea "$issues")"; c="$(jq length <<<"$ideas")"
[ "$c" -gt 0 ] && add 1 ideas "$c idea(s) from the digest await your decision: $(nums <<<"$ideas"). Accept by labeling factory:spec, or close." "gh issue edit $(jq -r '.[0].number' <<<"$ideas") --add-label factory:spec"

specs="$(by_label factory:spec "$issues")"; c="$(jq length <<<"$specs")"
[ "$c" -gt 0 ] && add 2 specs "$c approved spec(s) are not planned yet: $(nums <<<"$specs")." ".factory/bin/run-agent.sh planner $(jq -r '.[0].number' <<<"$specs")"

ready="$(by_label status:ready "$issues")"; c="$(jq length <<<"$ready")"
if [ "$c" -gt 0 ]; then
  nxt="$(try "$BIN/next-issue.sh" any)"
  if [ -n "$nxt" ]; then
    kind=builder; jq -e --argjson n "$nxt" 'any(.[]; .number==$n and any(.labels[]?; .name=="type:bug"))' <<<"$ready" >/dev/null 2>&1 && kind=fixer
    add 2 ready "$c issue(s) are ready to build; next is #$nxt (the build workflow picks it up automatically in CI)." ".factory/bin/run-agent.sh $kind $nxt"
  else add 2 blocked "$c ready issue(s) are all waiting on a dependency (Depends on #N)." "gh issue list --label status:ready"; fi
fi

fprs="$(jq -c '[.[] | select((.headRefName // "")|startswith("factory/")) | select(any(.labels[]?; .name=="status:needs-human")|not)]' <<<"$prs")"
unrev="$(jq -c '[.[] | select((any(.labels[]?; .name=="review:approved" or .name=="review:changes-requested"))|not)]' <<<"$fprs")"; c="$(jq length <<<"$unrev")"
[ "$c" -gt 0 ] && add 2 review "$c factory PR(s) have no review verdict yet: $(nums <<<"$unrev")." ".factory/bin/run-agent.sh reviewer $(jq -r '.[0].number' <<<"$unrev")"
chg="$(by_label review:changes-requested "$fprs")"; c="$(jq length <<<"$chg")"
[ "$c" -gt 0 ] && add 2 changes "$c PR(s) have review changes requested: $(nums <<<"$chg")." ".factory/bin/run-agent.sh shepherd $(jq -r '.[0].number' <<<"$chg")"
appr="$(jq -c --arg t ",$tiers," "$TIER"' [.[] | select(any(.labels[]?; .name=="review:approved") and (tier as $tr | $t | contains("," + $tr + ","))) ]' <<<"$fprs")"; c="$(jq length <<<"$appr")"
[ "$c" -gt 0 ] && add 2 merge "$c approved PR(s) may be ready to merge once CI is green: $(nums <<<"$appr")." ".factory/bin/run-agent.sh shepherd $(jq -r '.[0].number' <<<"$appr")"

runs="$(try gh run list --status failure --limit 15 --json workflowName,createdAt,url)"; runs="${runs:-[]}"
bad="$(jq -c '[.[] | select(((.workflowName // "")|startswith("factory-")) and ((.createdAt|fromdateiso8601) > (now-86400)))]' <<<"$runs" 2>/dev/null || echo '[]')"; c="$(jq length <<<"$bad" 2>/dev/null || echo 0)"
[ "$c" -gt 0 ] && add 2 failed-runs "$c factory workflow run(s) failed in the last 24h. Each agent run posts a report comment with its log tail." "gh run view --log-failed $(jq -r '.[0].url' <<<"$bad")"

stuck_min="${FACTORY_STUCK_MIN:-30}"
live="$(try gh run list --status in_progress --limit 20 --json workflowName,createdAt,url,databaseId)"; live="${live:-[]}"
stuck="$(jq -c --argjson m "$stuck_min" '[.[] | select(((.workflowName // "")|startswith("factory-")) and ((.createdAt|fromdateiso8601) < (now - ($m*60))))]' <<<"$live" 2>/dev/null || echo '[]')"; c="$(jq length <<<"$stuck" 2>/dev/null || echo 0)"
[ "$c" -gt 0 ] && add 1 stuck-runs "$c factory run(s) have been running over $stuck_min min and look stuck (often waiting on a check). Cancel, then re-run." "gh run cancel $(jq -r '.[0].databaseId' <<<"$stuck")"

if ! has_prio 1 && ! has_prio 2; then
  add 3 idle "Nothing is waiting. To start work, describe an outcome as a spec and label it factory:spec." "gh issue create --title 'Spec: <outcome>' --body-file spec.md --label factory:spec"
fi
has_prio 0 && add 4 doctor "Deep check of tokens, permissions, CI and model: it exercises the exact calls the scripts make." ".factory/bin/doctor.sh"
if [ -z "${CI:-}" ] && ! command -v herdr >/dev/null 2>&1 && ! command -v tmux >/dev/null 2>&1; then
  add 4 mux "Install herdr or tmux to watch agents run live; each run gets its own pane or window." "https://herdr.dev  or  brew install tmux"
fi

[ "$fmt" = text ] && { echo "Factory status for ${repo:-this repo} (engine: $engine${model:+, model: $model}; auto-merge tiers: $tiers)"; }
render
