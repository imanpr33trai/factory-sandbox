#!/usr/bin/env bash
# Shared helpers. Source me: source "$(dirname "$0")/lib.sh"
set -euo pipefail
FACTORY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOT="$(cd "$FACTORY_DIR/.." && pwd)"
BIN="$FACTORY_DIR/bin"
export ROOT BIN
log() { printf '[factory] %s\n' "$*" >&2; }
need() { command -v "$1" >/dev/null 2>&1 || { log "missing dependency: $1"; exit 127; }; }
need gh; need git; need jq
# FACTORY_DRY_RUN=1 prints mutating commands instead of running them.
run() { if [ "${FACTORY_DRY_RUN:-0}" = 1 ]; then log "DRY: $*"; else "$@"; fi; }
# Kill switch: set repo variable FACTORY_ENABLED=false to pause every agent.
require_enabled() {
  local v="${FACTORY_ENABLED:-}"
  [ -n "$v" ] || v="$(gh variable get FACTORY_ENABLED 2>/dev/null || echo true)"
  [ "$v" != false ] || { log "factory paused (FACTORY_ENABLED=false)"; exit 0; }
}
default_branch() { gh repo view --json defaultBranchRef -q .defaultBranchRef.name; }
slug() { tr '[:upper:]' '[:lower:]' <<<"$1" | sed -E 's/[^a-z0-9]+/-/g;s/^-+|-+$//g' | cut -c1-40; }
# Strip secrets from text on stdin (token shapes plus the exact values of known secret env vars).
redact() {
  local line s v redact_list=()
  for v in NVIDIA_API_KEY ANTHROPIC_API_KEY OPENAI_API_KEY GH_TOKEN GITHUB_TOKEN CLAUDE_CODE_OAUTH_TOKEN FACTORY_TOKEN; do
    s="${!v:-}"; [ "${#s}" -ge 8 ] && redact_list+=("$s")
  done
  sed -E 's/nvapi-[A-Za-z0-9_-]{8,}/[REDACTED]/g; s/gh[pousr]_[A-Za-z0-9]{20,}/[REDACTED]/g; s/github_pat_[A-Za-z0-9_]{20,}/[REDACTED]/g; s/sk-[A-Za-z0-9_-]{20,}/[REDACTED]/g; s/AKIA[0-9A-Z]{16}/[REDACTED]/g; s/(Bearer )[A-Za-z0-9._~+\/=-]{20,}/\1[REDACTED]/g' |
  while IFS= read -r line || [ -n "$line" ]; do
    for s in ${redact_list[@]+"${redact_list[@]}"}; do line="${line//"$s"/[REDACTED]}"; done
    printf '%s\n' "$line"
  done
}
