#!/usr/bin/env bash
# One-time setup: labels, repo variables, adapters. usage: init.sh [claude|codex|opencode]
source "$(dirname "$0")/lib.sh"
engine="${1:-claude}"
gh auth status >/dev/null 2>&1 || { log "run: gh auth login"; exit 1; }
"$BIN/bootstrap-labels.sh"
run gh variable set FACTORY_ENABLED --body true
run gh variable set FACTORY_AGENT --body "$engine"
run gh variable set FACTORY_AUTOMERGE_TIERS --body low
"$BIN/sync-adapters.sh"
cat >&2 <<MSG
[factory] done. Remaining manual steps:
  1. Secret FACTORY_TOKEN  : fine-grained PAT or GitHub App token (contents, issues, pull requests: write).
                             Needed so agent-created PRs and labels trigger the next workflow.
  2. Provider secret       : ANTHROPIC_API_KEY (claude/opencode) or OPENAI_API_KEY (codex).
  3. Edit AGENTS.md        : fill in install, lint, test, build and smoke commands.
  4. Edit risk-tiers.tsv   : match your repo's sensitive paths.
MSG
