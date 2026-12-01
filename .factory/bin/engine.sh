#!/usr/bin/env bash
# Internal: run the selected engine headlessly with the prompt in $FACTORY_PROMPT_FILE.
# Called by run-agent.sh through mux.sh (so it executes inside the multiplexer pane).
# Resilience: a rate limit (HTTP 429) is retried with backoff; a model that keeps failing or has been retired is
# replaced by the next one in FACTORY_MODEL_FALLBACKS (comma list). Retries set FACTORY_RESUME=1 so claim-issue.sh
# and branch.sh continue interrupted work instead of starting over.
# env: FACTORY_AGENT=claude|codex|opencode  FACTORY_MODEL  FACTORY_MODEL_FALLBACKS  FACTORY_RETRIES (2)  FACTORY_RETRY_SLEEP (60s, x attempt)
#      FACTORY_MAX_BUDGET_USD (claude)  FACTORY_CODEX_SANDBOX (codex)
source "$(dirname "$0")/lib.sh"
engine="${FACTORY_AGENT:-claude}"
prompt="$(cat "${FACTORY_PROMPT_FILE:?FACTORY_PROMPT_FILE not set}")"
cd "$ROOT" || exit 1
RATE='(^|[^0-9])429([^0-9]|$)|rate.?limit|too many requests|quota exceeded|requests per minute'
GONE='model[^.]{0,80}(not found|does not exist|deprecated|retired|end.of.life|unavailable|no longer)|(not found|does not exist|no longer)[^.]{0,40}model'

build_cmd() { # <model or empty> -> sets cmd[]
  local m="$1" extra=()
  [ -z "$m" ] || extra+=(--model "$m")
  case "$engine" in
    claude)
      need claude
      [ -z "${FACTORY_MAX_BUDGET_USD:-}" ] || extra+=(--max-budget-usd "$FACTORY_MAX_BUDGET_USD")
      cmd=(claude -p "$prompt" --permission-mode acceptEdits ${extra[@]+"${extra[@]}"}) ;;
    codex)
      need codex
      cmd=(codex exec --sandbox "${FACTORY_CODEX_SANDBOX:-workspace-write}" ${extra[@]+"${extra[@]}"} "$prompt") ;;
    opencode)
      need opencode
      cmd=(opencode run ${extra[@]+"${extra[@]}"} "$prompt") ;;
    *) log "unknown FACTORY_AGENT '$engine' (claude|codex|opencode)"; exit 2 ;;
  esac
}

if [ "$engine" = opencode ] && [ -z "${FACTORY_MODEL:-}" ] && ! jq -e '.model' "$ROOT/opencode.json" >/dev/null 2>&1; then
  log "no model configured for opencode. Run: NVIDIA_API_KEY=... .factory/bin/nim-check.sh --pick --write   (or set FACTORY_MODEL)"
  exit 2
fi

IFS=',' read -ra fallbacks <<<"${FACTORY_MODEL_FALLBACKS:-}"
models=("${FACTORY_MODEL:-}")
for m in ${fallbacks[@]+"${fallbacks[@]}"}; do [ -z "$m" ] || models+=("$m"); done
retries="${FACTORY_RETRIES:-2}"; base="${FACTORY_RETRY_SLEEP:-60}"
alog="$(mktemp)"; trap 'rm -f "$alog"' EXIT
rc=1
for m in "${models[@]}"; do
  n=0
  while :; do
    build_cmd "$m"
    if [ "${FACTORY_DRY_RUN:-0}" = 1 ]; then log "DRY: would run '${cmd[0]}' with a ${#prompt}-character prompt (model: ${m:-default})"; exit 0; fi
    set +e; "${cmd[@]}" 2>&1 | tee "$alog"; rc="${PIPESTATUS[0]}"; set -e
    [ "$rc" -ne 0 ] || exit 0
    if grep -qiE "$GONE" "$alog"; then
      log "model '${m:-default}' looks retired or unavailable; trying the next model"; export FACTORY_RESUME=1; break
    fi
    if grep -qiE "$RATE" "$alog"; then
      if [ "$n" -lt "$retries" ]; then
        n=$((n + 1)); w=$((base * n)); log "rate limited (retry $n of $retries); waiting ${w}s, then resuming"
        sleep "$w"; export FACTORY_RESUME=1; continue
      fi
      log "rate limit persisted on '${m:-default}'"; export FACTORY_RESUME=1; break
    fi
    exit "$rc"
  done
done
log "all configured models failed (set FACTORY_MODEL_FALLBACKS to add more)"
exit "$rc"
