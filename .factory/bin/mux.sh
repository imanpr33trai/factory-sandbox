#!/usr/bin/env bash
# Run a command inside a terminal-multiplexer pane and wait for it. Backends, in order: herdr, tmux, direct.
# usage: mux.sh run <label> -- <command> [args...]     exit code = the command's own exit code
#        mux.sh backend                                print the backend that would be used
# env:   FACTORY_MUX=auto|herdr|tmux|none   (default auto; CI always uses none)
#        FACTORY_RUN_TIMEOUT=3600  FACTORY_KEEP_PANES=0|1  FACTORY_TMUX_SESSION=factory  FACTORY_HERDR_WORKSPACE=factory-<repo>
source "$(dirname "$0")/lib.sh"

herdr_ok() { command -v herdr >/dev/null 2>&1 && herdr workspace list >/dev/null 2>&1; }
tmux_ok()  { command -v tmux >/dev/null 2>&1; }

backend() {
  case "${FACTORY_MUX:-auto}" in
    none) echo none ;;
    herdr) if herdr_ok; then echo herdr; else log "FACTORY_MUX=herdr but no reachable herdr server; run 'herdr' in another terminal first"; return 1; fi ;;
    tmux) if tmux_ok; then echo tmux; else log "FACTORY_MUX=tmux but tmux is not installed"; return 1; fi ;;
    auto)
      if [ -n "${CI:-}" ]; then echo none
      elif herdr_ok; then echo herdr
      elif tmux_ok; then echo tmux
      else echo none; fi ;;
    *) log "unknown FACTORY_MUX '${FACTORY_MUX}' (auto|herdr|tmux|none)"; return 1 ;;
  esac
}

# Writes a private job script (it carries the credentials the pane needs, because panes inherit the
# multiplexer server's environment, not ours). The script deletes itself when it exits.
make_job() { # label command...
  local label="$1" v; shift
  mkdir -p "$FACTORY_DIR/.run"
  JOB="$FACTORY_DIR/.run/$label.job.sh"; RCFILE="$FACTORY_DIR/.run/$label.rc"
  LOG="${FACTORY_LOG:-$FACTORY_DIR/.run/$label.log}"
  mkdir -p "$(dirname "$LOG")"; rm -f "$RCFILE"
  (
    umask 077
    {
      echo '#!/usr/bin/env bash'
      printf 'cd %q || exit 97\n' "$ROOT"
      for v in PATH HOME GH_TOKEN GITHUB_TOKEN ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN OPENAI_API_KEY NVIDIA_API_KEY; do
        [ -n "${!v:-}" ] && printf 'export %s=%q\n' "$v" "${!v}"
      done
      while IFS= read -r v; do printf 'export %s=%q\n' "$v" "${!v}"; done < <(compgen -e | grep -E '^FACTORY_' || true)
      echo 'export FACTORY_IN_MUX=1'
      echo "trap 'rm -f \"\$0\"' EXIT"
      printf '{ '; printf '%q ' "$@"; printf '; } 2>&1 | tee -a %q\n' "$LOG"
      echo 'rc=${PIPESTATUS[0]}'
      printf 'echo $rc > %q\n' "$RCFILE"
      echo 'exit $rc'
    } > "$JOB"
  )
  chmod 700 "$JOB"
}

# Sets RC from the rc file; $1 = liveness function, rest = its args.
wait_rc() {
  local alive="$1" waited=0 limit="${FACTORY_RUN_TIMEOUT:-3600}"; shift
  while [ ! -s "$RCFILE" ]; do
    if ! "$alive" "$@"; then
      sleep 1
      [ -s "$RCFILE" ] && break
      log "terminal closed before the command reported an exit code"; RC=125; return 0
    fi
    sleep 2; waited=$((waited + 2))
    if [ "$waited" -ge "$limit" ]; then log "timed out after ${limit}s"; RC=124; return 0; fi
  done
  RC="$(tr -d '[:space:]' < "$RCFILE")"
}

run_none() {
  bash "$JOB" || true
  if [ -s "$RCFILE" ]; then RC="$(tr -d '[:space:]' < "$RCFILE")"; else RC=1; fi
  return 0
}

tmux_alive() { tmux list-windows -t "$1" -F '#{window_name}' 2>/dev/null | grep -qx "$2"; }
run_tmux() {
  local s="${FACTORY_TMUX_SESSION:-factory}" w
  w="$(printf '%s' "$1" | tr -c 'a-zA-Z0-9_-' '-')"; w="${w:0:40}"
  tmux has-session -t "$s" 2>/dev/null || tmux new-session -d -s "$s" -n dashboard -c "$ROOT" || return 200
  tmux new-window -d -t "$s:" -n "$w" -c "$ROOT" "bash $(printf '%q' "$JOB")" || return 200
  log "tmux: watch live with  tmux attach -t $s  (window $w)"
  wait_rc tmux_alive "$s" "$w"
  if [ "${FACTORY_KEEP_PANES:-0}" != 1 ]; then tmux kill-window -t "$s:$w" 2>/dev/null || true; fi
  return 0
}

# Dead only if herdr lists panes for the workspace and ours is missing (unknown output => assume alive).
herdr_alive() {
  local out ids
  out="$(herdr pane list --workspace "$1" 2>/dev/null)" || return 0
  ids="$(jq -r '[.. | objects | .pane_id? // empty] | .[]' <<<"$out" 2>/dev/null || true)"
  [ -n "$ids" ] || return 0
  grep -qx "$2" <<<"$ids"
}
run_herdr() {
  local wsl="${FACTORY_HERDR_WORKSPACE:-factory-$(basename "$ROOT")}" ws out pane
  ws="$(herdr workspace list 2>/dev/null | jq -r --arg l "$wsl" '[.. | objects | select(.label? == $l) | .workspace_id? // empty][0] // empty' 2>/dev/null || true)"
  if [ -z "$ws" ]; then
    out="$(herdr workspace create --cwd "$ROOT" --label "$wsl" --no-focus 2>/dev/null || herdr workspace create --cwd "$ROOT" --label "$wsl" 2>/dev/null || true)"
    ws="$(jq -r '[.. | objects | .workspace_id? // empty][0] // empty' <<<"$out" 2>/dev/null || true)"
  fi
  [ -n "$ws" ] || { log "herdr: could not find or create workspace '$wsl'"; return 200; }
  out="$(herdr tab create --workspace "$ws" --cwd "$ROOT" --label "$1" --no-focus 2>/dev/null)" || return 200
  pane="$(jq -r '.result.root_pane.pane_id // ([.. | objects | .pane_id? // empty][0]) // empty' <<<"$out" 2>/dev/null || true)"
  [ -n "$pane" ] || { log "herdr: could not read the new pane id"; return 200; }
  herdr pane run "$pane" "bash $(printf '%q' "$JOB")" >/dev/null || return 200
  log "herdr: running in workspace '$wsl', tab '$1' (pane $pane). Open herdr to watch."
  wait_rc herdr_alive "$ws" "$pane"
  if [ "${FACTORY_KEEP_PANES:-1}" != 1 ]; then herdr pane close "$pane" >/dev/null 2>&1 || true; fi
  return 0
}

case "${1:-}" in
  backend) backend ;;
  run)
    shift; label="${1:?label}"; shift
    [ "${1:-}" = "--" ] && shift
    [ "$#" -gt 0 ] || { log "mux.sh run: no command given"; exit 2; }
    make_job "$label" "$@"
    b="$(backend)" || { rm -f "$JOB"; exit 2; }
    if [ "${FACTORY_MUX:-auto}" = auto ]; then
      case "$b" in herdr) chain="herdr tmux none" ;; tmux) chain="tmux none" ;; *) chain=none ;; esac
    else chain="$b"; fi
    RC=1
    for be in $chain; do
      [ "$be" = tmux ] && ! tmux_ok && continue
      set +e; "run_$be" "$label"; st=$?; set -e
      [ "$st" = 200 ] || break
      log "backend '$be' setup failed, trying the next one"
    done
    [ -f "$JOB" ] && [ "${st:-0}" = 200 ] && rm -f "$JOB"
    exit "${RC:-1}" ;;
  *) echo "usage: mux.sh run <label> -- <cmd...> | mux.sh backend" >&2; exit 2 ;;
esac
