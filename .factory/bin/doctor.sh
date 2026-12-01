#!/usr/bin/env bash
# Verifies this machine or CI runner can do everything the factory needs, by exercising the exact calls it makes.
# usage: doctor.sh [--ci]      exit 1 if any check FAILs.  --ci = fail-fast preflight for workflows (no admin-only checks)
source "$(dirname "$0")/lib.sh"
set +e
mode=local; [ "${1:-}" = "--ci" ] && mode=ci
fails=0; warns=0
pass() { printf 'PASS  %s\n' "$*"; }
note() { printf 'INFO  %s\n' "$*"; }
warn() { printf 'WARN  %s\n' "$*"; warns=$((warns + 1)); }
fail() { printf 'FAIL  %s\n' "$*"; fails=$((fails + 1)); }
TOKEN_FIX='Fix: classic PAT needs scopes repo + read:org. Fine-grained PAT needs Contents RW, Issues RW, Pull requests RW, Actions R, Checks R, Commit statuses R, Metadata R. Sandbox shortcut: .factory/bin/init.sh --token-from-gh'

# probe <name> <fix text> <command...>: PASS on success; permission-looking errors FAIL with the fix, others WARN.
probe() {
  local name="$1" fix="$2" out rc; shift 2
  out="$("$@" 2>&1)"; rc=$?
  if [ "$rc" -eq 0 ]; then pass "$name"; return 0; fi
  if grep -qiE 'scope|not accessible|resource protected|403|401|bad credentials|requires authentication' <<<"$out"; then
    fail "$name: $(head -c 220 <<<"$out" | tr '\n' ' ')"; echo "      $fix"
  else
    warn "$name: $(head -c 160 <<<"$out" | tr '\n' ' ')"
  fi
  return 1
}

# ---- identity and scopes
probe "GitHub API reachable, token accepted" "$TOKEN_FIX" gh api rate_limit || true
login="$(gh api user -q .login 2>/dev/null)"
if [ -n "$login" ]; then note "acting as $login"; else note "token has no user identity (GitHub App or Actions token)"; fi
hdr="$(gh api -i rate_limit 2>/dev/null | tr -d '\r' | grep -i '^x-oauth-scopes:' | head -1)"
if [ -n "$hdr" ]; then
  scopes="${hdr#*:}"
  if grep -qE '(^|[ ,])repo([ ,]|$)' <<<"$scopes"; then pass "classic token has the repo scope ($scopes )"
  else fail "classic token lacks the repo scope (has:$scopes)"; echo "      $TOKEN_FIX"; fi
  grep -q 'read:org' <<<"$scopes" || warn "token lacks read:org: raw 'gh pr edit' and some GraphQL calls will fail (the kit's scripts use REST for labels, but agents may call gh directly)"
else
  note "fine-grained or app token: scopes cannot be listed, so each capability is probed below"
fi

# ---- reads (the same fields the scripts request)
probe "read repository" "$TOKEN_FIX" gh repo view --json nameWithOwner,defaultBranchRef
probe "read issues" "$TOKEN_FIX" gh issue list --limit 1 --json number,title,labels
probe "read pull requests" "$TOKEN_FIX" gh pr list --state all --limit 1 --json number,labels,reviewDecision,isDraft,headRefName
probe "read workflow runs" "$TOKEN_FIX" gh run list --limit 1 --json databaseId,workflowName
prs="$(gh pr list --state all --limit 1 --json number 2>/dev/null)"
pr="$(jq -r '.[0].number // empty' <<<"$prs" 2>/dev/null)"
if [ -n "$pr" ]; then
  probe "read PR #$pr (state, labels, review decision)" "$TOKEN_FIX" gh pr view "$pr" --json state,isDraft,labels,reviewDecision
  probe "read PR #$pr labels over REST" "$TOKEN_FIX" "$BIN/labels.sh" list "$pr"
  out="$(gh pr checks "$pr" --json name,bucket,workflow 2>&1)"
  if jq -e 'type=="array"' <<<"$out" >/dev/null 2>&1; then pass "read CI checks of PR #$pr"
  elif grep -qiE 'no checks reported' <<<"$out"; then pass "read CI checks of PR #$pr (none reported)"
  elif grep -qiE 'scope|not accessible|403|401' <<<"$out"; then
    fail "read CI checks of PR #$pr: $(head -c 200 <<<"$out" | tr '\n' ' ')"; echo "      Fine-grained tokens need Checks: read and Commit statuses: read; classic tokens need repo."
  else warn "read CI checks of PR #$pr: $(head -c 160 <<<"$out" | tr '\n' ' ')"; fi
else
  note "no pull request exists yet, so PR reads are not probed"
fi

# ---- write probe: create and delete a throwaway label (proves Issues: write, which labels/comments/claims use)
if probe "write labels (create/delete a probe label)" "$TOKEN_FIX" gh api -X POST "repos/{owner}/{repo}/labels" -f name=factory-doctor-probe -f color=ededed; then
  gh api -X DELETE "repos/{owner}/{repo}/labels/factory-doctor-probe" >/dev/null 2>&1
fi

engine="${FACTORY_AGENT:-}"
if [ "$mode" = ci ]; then
  [ "${FACTORY_HAS_TOKEN:-true}" = false ] && warn "secret FACTORY_TOKEN is not set: the default GITHUB_TOKEN is used, so PRs and labels agents create will NOT trigger the next workflow"
  engine="${engine:-claude}"
else
  [ -n "$engine" ] || engine="$(gh variable list --json name,value 2>/dev/null | jq -r '.[]? | select(.name=="FACTORY_AGENT") | .value' 2>/dev/null)"
  engine="${engine:-claude}"
fi

# ---- engine credentials
case "$engine" in
  claude) keys="ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN" ;;
  codex) keys="OPENAI_API_KEY" ;;
  *) keys="NVIDIA_API_KEY ANTHROPIC_API_KEY OPENAI_API_KEY" ;;
esac
if [ "$mode" = ci ]; then
  have=0; for k in $keys; do [ -n "${!k:-}" ] && have=1; done
  if [ "$have" = 1 ]; then pass "provider credential present for engine '$engine'"
  else fail "no provider credential in the job environment for engine '$engine' (need one of: $keys). Add it as a repository secret."; fi
else
  secrets="$(gh secret list --json name -q '.[].name' 2>/dev/null)"
  if [ -z "$secrets" ]; then warn "cannot list secrets (needs repo admin); verify FACTORY_TOKEN and a provider key exist"
  else
    grep -qx FACTORY_TOKEN <<<"$secrets" && pass "secret FACTORY_TOKEN exists" || fail "secret FACTORY_TOKEN is missing (gh secret set FACTORY_TOKEN, or init.sh --token-from-gh)"
    have=0; for k in $keys; do grep -qx "$k" <<<"$secrets" && have=1; done
    [ "$have" = 1 ] && pass "provider secret exists for engine '$engine'" || fail "no provider secret for engine '$engine' (need one of: $keys)"
  fi
  wfs="$(gh workflow list --json name -q '.[].name' 2>/dev/null)"
  grep -qx CI <<<"$wfs" && pass "a workflow named CI exists" || fail "no workflow named CI (merge-pr.sh needs CI checks; init.sh scaffolds one)"
  grep -qE '^- (Stack|Install):.*TODO' "$ROOT/AGENTS.md" 2>/dev/null && warn "AGENTS.md still has TODO commands (init.sh fills them when it can detect your stack)"
  if git remote get-url origin >/dev/null 2>&1; then
    [ -n "$(git ls-remote --heads origin 2>/dev/null)" ] && pass "remote has a default branch" || fail "remote repository is empty: run init.sh (it seeds an initial commit) or push a commit"
  else fail "no 'origin' remote configured"; fi
fi

# ---- model still served? (catches retired defaults before any agent runs)
model="${FACTORY_MODEL:-}"
if [ -z "$model" ] && [ "$mode" = local ]; then model="$(gh variable list --json name,value 2>/dev/null | jq -r '.[]? | select(.name=="FACTORY_MODEL") | .value' 2>/dev/null)"; fi
if [ "$engine" = opencode ] && [ -z "$model" ] && ! jq -e '.model' "$ROOT/opencode.json" >/dev/null 2>&1; then
  fail "no model configured for opencode. Run: NVIDIA_API_KEY=... .factory/bin/nim-check.sh --pick --write"
elif [[ "$model" == nvidia/* ]] && [ -n "${NVIDIA_API_KEY:-}" ]; then
  mid="${model#nvidia/}"
  listing="$(curl -sS -m 20 -H "Authorization: Bearer $NVIDIA_API_KEY" "${NVIDIA_BASE_URL:-https://integrate.api.nvidia.com/v1}/models" 2>/dev/null)"
  if jq -e --arg m "$mid" '[.data[]? | select(.id==$m)] | length > 0' <<<"$listing" >/dev/null 2>&1; then pass "model '$mid' is served by NVIDIA NIM"
  elif jq -e '.data' <<<"$listing" >/dev/null 2>&1; then fail "model '$mid' is not served any more (retired?). Run: .factory/bin/nim-check.sh --pick --write"
  else warn "could not list NVIDIA models (network or key problem)"; fi
fi

echo; echo "doctor: $fails failed, $warns warnings ($mode mode)"
[ "$fails" -eq 0 ]
