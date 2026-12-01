#!/usr/bin/env bash
# One-time, idempotent setup. Safe to re-run.
# usage: init.sh [claude|codex|opencode] [model] [flags]
#   --engine E  --model M     engine and model (positional form also works)
#   --token-from-gh           store your current `gh auth token` as secret FACTORY_TOKEN (sandbox shortcut: broad scope!)
#   --yes                     skip the confirmation for --token-from-gh
#   --skip-ci                 do not scaffold a CI workflow
#   --no-seed                 never commit and push the kit to an empty remote
# It: detects your stack and fills AGENTS.md, scaffolds CI, picks a live model (opencode+NVIDIA), generates adapters,
# seeds an empty remote with an initial commit on main, configures squash-merge, creates labels and variables, then runs doctor.sh.
source "$(dirname "$0")/lib.sh"
engine=claude; model=""; token_gh=0; yes=0; skip_ci=0; seed=1; pos=0
while [ $# -gt 0 ]; do
  case "$1" in
    --engine) engine="$2"; shift 2 ;;
    --model) model="$2"; shift 2 ;;
    --token-from-gh) token_gh=1; shift ;;
    --yes) yes=1; shift ;;
    --skip-ci) skip_ci=1; shift ;;
    --no-seed) seed=0; shift ;;
    -*) log "unknown flag $1"; exit 2 ;;
    *) pos=$((pos + 1)); if [ "$pos" = 1 ]; then engine="$1"; else model="$1"; fi; shift ;;
  esac
done
cd "$ROOT" || exit 1
gh auth status >/dev/null 2>&1 || { log "run: gh auth login"; exit 1; }
git rev-parse --git-dir >/dev/null 2>&1 || { log "not a git repository: run 'git init' and add an origin remote first"; exit 1; }
git remote get-url origin >/dev/null 2>&1 || { log "no 'origin' remote. Create the repo first, e.g.: gh repo create <name> --private --source . --remote origin"; exit 1; }

# ---- 1. stack detection -> AGENTS.md and CI
info="$("$BIN/stack.sh" "$ROOT")"; get() { sed -n "s/^$1=//p" <<<"$info" | head -1; }
stack="$(get STACK)"; log "detected stack: $stack"
[ -z "$(get NOTE)" ] || log "note: $(get NOTE)"
if [ "$stack" != unknown ] && grep -qE '^- (Stack|Install):.*TODO' AGENTS.md 2>/dev/null; then
  awk -v stack="$stack" -v i="$(get INSTALL)" -v l="$(get LINT)" -v t="$(get TEST)" -v b="$(get BUILD)" -v s="$(get SMOKE)" '
    function v(x) { return x == "" ? "true" : x }
    /^- Stack:.*TODO/ { print "- Stack: " stack " (detected)"; next }
    /^- Install:.*TODO/ { print "- Install: `" v(i) "`   Lint: `" v(l) "`   Test: `" v(t) "`   Build: `" v(b) "`   Smoke: `" v(s) "`"; next }
    { print }' AGENTS.md > AGENTS.md.new && mv AGENTS.md.new AGENTS.md
  log "filled the Project section of AGENTS.md"
fi
write_ci() {
  local setup="" steps="" c
  case "$stack" in
    node) setup='      - uses: actions/setup-node@v4
        with:
          node-version: 22' ;;
    python) setup='      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"' ;;
    go) setup='      - uses: actions/setup-go@v5
        with:
          go-version-file: go.mod' ;;
  esac
  for c in "$(get INSTALL)" "$(get LINT)" "$(get TEST)" "$(get BUILD)"; do [ -z "$c" ] || steps="$steps      - run: $c
"; done
  [ -n "$(get TEST)" ] || steps="$steps      - run: echo \"::warning::No test command detected; this CI does not run tests\"
"
  mkdir -p .github/workflows
  {
    printf 'name: CI\non:\n  push:\n    branches: [main, master]\n  pull_request:\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: actions/checkout@v4\n'
    [ -z "$setup" ] || printf '%s\n' "$setup"
    printf '%s' "$steps"
  } > .github/workflows/ci.yml
}
if [ "$skip_ci" = 0 ] && ! grep -lqE '^name:[[:space:]]*"?CI"?[[:space:]]*$' .github/workflows/*.yml 2>/dev/null; then
  if [ "$stack" = unknown ]; then log "no CI scaffolded: stack not recognised. Add a workflow named CI that runs your tests (merging is blocked without checks)."
  else write_ci; log "scaffolded .github/workflows/ci.yml for $stack"; fi
fi

# ---- 2. model (opencode + NVIDIA): pick one that is live and can call tools, never a hardcoded default
if [ "$engine" = opencode ] && [ -z "$model" ] && ! jq -e '.model' opencode.json >/dev/null 2>&1; then
  if [ -n "${NVIDIA_API_KEY:-}" ]; then
    model="$("$BIN/nim-check.sh" --pick --write | tail -1)" || { log "could not pick a working NVIDIA model"; model=""; }
  else log "set NVIDIA_API_KEY and re-run so a live tool-calling model can be picked (nim-check.sh --pick --write)"; fi
elif [ "$engine" = opencode ] && [ -z "$model" ]; then model="$(jq -r '.model' opencode.json)"; fi

# ---- 3. adapters, then seed an empty remote
"$BIN/sync-adapters.sh"
if [ -z "$(git ls-remote --heads origin 2>/dev/null)" ]; then
  if [ "$seed" = 1 ]; then
    log "the remote is empty: creating an initial commit on main and pushing it"
    git rev-parse HEAD >/dev/null 2>&1 || git checkout -q -B main
    [ "$(git symbolic-ref --short HEAD 2>/dev/null)" = main ] || git branch -M main
    git config user.name >/dev/null 2>&1 || git config user.name "factory-bot"
    git config user.email >/dev/null 2>&1 || git config user.email "factory-bot@users.noreply.github.com"
    git add -A && git commit -q -m "chore: add software factory kit" || true
    git push -u origin main
    run gh repo edit --default-branch main >/dev/null 2>&1 || true
  else log "the remote is empty and --no-seed was given: push a first commit yourself"; fi
else
  git diff --quiet HEAD -- 2>/dev/null && [ -z "$(git ls-files --others --exclude-standard | head -1)" ] \
    || log "commit and push the kit (including .github/workflows) to the default branch, or the workflows will not run"
fi

# ---- 4. repo settings, labels, variables
run gh repo edit --delete-branch-on-merge --enable-squash-merge >/dev/null 2>&1 || log "could not change merge settings (needs admin); enable squash merge and auto-delete branches manually"
"$BIN/bootstrap-labels.sh"
run gh variable set FACTORY_ENABLED --body true
run gh variable set FACTORY_AGENT --body "$engine"
run gh variable set FACTORY_AUTOMERGE_TIERS --body low
[ -z "$model" ] || run gh variable set FACTORY_MODEL --body "$model"

# ---- 5. token
if [ "$token_gh" = 1 ]; then
  if [ "$yes" != 1 ]; then
    printf 'This stores YOUR gh login token (repo, read:org, workflow scopes) as secret FACTORY_TOKEN. Use only for a sandbox repo. Continue? [y/N] ' >&2
    read -r ans; [[ "$ans" =~ ^[Yy] ]] || { log "skipped storing the token"; token_gh=0; }
  fi
  [ "$token_gh" = 0 ] || { gh auth token | run gh secret set FACTORY_TOKEN && log "secret FACTORY_TOKEN set from your gh login"; }
fi
cat >&2 <<MSG
[factory] token note: FACTORY_TOKEN must be able to do what the scripts do. Classic PAT: scopes repo + read:org.
          Fine-grained PAT: Contents RW, Issues RW, Pull requests RW, Actions R, Checks R, Commit statuses R, Metadata R.
          Provider key secret: ANTHROPIC_API_KEY (claude), OPENAI_API_KEY (codex), NVIDIA_API_KEY (opencode + NVIDIA).
MSG
echo >&2; log "verifying with doctor.sh ..."
"$BIN/doctor.sh" || log "doctor found problems (above). Fix them, then re-run init.sh or doctor.sh."
log "next: .factory/bin/factory next   (or ask your agent: \"what now?\")"
