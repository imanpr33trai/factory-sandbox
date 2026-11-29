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
