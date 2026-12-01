#!/usr/bin/env bash
# Internal: run the selected engine headlessly with the prompt in $FACTORY_PROMPT_FILE.
# Called by run-agent.sh through mux.sh (so it executes inside the multiplexer pane).
# env: FACTORY_AGENT=claude|codex|opencode, FACTORY_MODEL, FACTORY_MAX_BUDGET_USD (claude), FACTORY_CODEX_SANDBOX (codex)
source "$(dirname "$0")/lib.sh"
engine="${FACTORY_AGENT:-claude}"
prompt="$(cat "${FACTORY_PROMPT_FILE:?FACTORY_PROMPT_FILE not set}")"
cd "$ROOT" || exit 1
extra=()
[ -n "${FACTORY_MODEL:-}" ] && extra+=(--model "$FACTORY_MODEL")
case "$engine" in
  claude)
    need claude
    [ -n "${FACTORY_MAX_BUDGET_USD:-}" ] && extra+=(--max-budget-usd "$FACTORY_MAX_BUDGET_USD")
    cmd=(claude -p "$prompt" --permission-mode acceptEdits ${extra[@]+"${extra[@]}"}) ;;
  codex)
    need codex
    cmd=(codex exec --sandbox "${FACTORY_CODEX_SANDBOX:-workspace-write}" ${extra[@]+"${extra[@]}"} "$prompt") ;;
  opencode)
    need opencode
    cmd=(opencode run ${extra[@]+"${extra[@]}"} "$prompt") ;;
  *) log "unknown FACTORY_AGENT '$engine' (claude|codex|opencode)"; exit 2 ;;
esac
if [ "${FACTORY_DRY_RUN:-0}" = 1 ]; then log "DRY: would run '${cmd[0]}' with a ${#prompt}-character prompt (model: ${FACTORY_MODEL:-default})"; exit 0; fi
"${cmd[@]}"
