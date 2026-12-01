#!/usr/bin/env bash
# Turn an agent's report into comments on its issue and PR (secrets redacted, copy kept in .factory/reports).
#   report.sh finalize --run-id ID --agent A --engine E --args "..." --rc N --duration S --report FILE --log FILE
#   report.sh post <agent> <report-file> [issue-or-pr-number]    for interactive sessions and native subagents
# Report format: line 1 "STATUS: done|noop|blocked|failed", optional "TARGET: #N" and "PR: #M", then markdown.
source "$(dirname "$0")/lib.sh"

hdr_num() { sed -n -E "1,6s/^$2:[[:space:]]*#?([0-9]+).*/\1/p" "$1" | head -1; }
hdr_status() { sed -n -E '1,6s/^STATUS:[[:space:]]*([A-Za-z]+).*/\1/p' "$1" | head -1 | tr '[:upper:]' '[:lower:]'; }

post_report() { # agent engine run_id rc duration report log args explicit_target
  local agent="$1" engine="$2" rid="$3" rc="$4" dur="$5" rep="$6" log="$7" args="$8" tgt="${9:-}"
  local status target pr first n f esc dash synth=0
  mkdir -p "$FACTORY_DIR/reports"
  if [ ! -s "$rep" ]; then
    synth=1; rep="$(mktemp)"
    if [ "$rc" = 0 ]; then printf 'STATUS: done\n## Summary\nThe agent finished without writing a report.\n' > "$rep"
    else printf 'STATUS: failed\n## Summary\nThe agent exited with code %s and wrote no report.\n' "$rc" > "$rep"; fi
  fi
  status="$(hdr_status "$rep")"; [ -n "$status" ] || status="done"
  [ "$rc" = 0 ] || status=failed
  cp "$rep" "$FACTORY_DIR/reports/$rid.md"

  if [ "$status" = noop ]; then log "report: nothing to do, not posting a comment"; [ "$synth" = 1 ] && rm -f "$rep"; return 0; fi

  target="${tgt:-$(hdr_num "$rep" TARGET)}"; pr="$(hdr_num "$rep" PR)"
  if [ -z "$target" ] && [ -z "$pr" ]; then
    first="${args%% *}"
    case "$agent" in planner|builder|fixer|reviewer|shepherd) [[ "$first" =~ ^[0-9]+$ ]] && target="$first" ;; esac
  fi

  f="$(mktemp)"; esc="$(printf '\033')"
  {
    echo "<!-- factory-report:$rid -->"
    echo "### factory / $agent ($engine): $status"
    echo "<sub>run \`$rid\` · exit $rc · ${dur}s</sub>"; echo
    awk 'NR<=6 && /^(STATUS|TARGET|PR):/ {next} {print}' "$rep"
    if [ "$status" = failed ] && [ -s "$log" ]; then
      echo; echo "<details><summary>Log tail</summary>"; echo; echo '```'
      tail -n 30 "$log" | sed -E "s/${esc}\\[[0-9;?]*[ -\\/]*[@-~]//g" | tr -d '\r'
      echo '```'; echo "</details>"
    fi
  } | redact | head -c 60000 > "$f"

  local posted=" "
  for n in $target $pr; do
    case "$posted" in *" $n "*) continue ;; esac
    run gh issue comment "$n" --body-file "$f" >/dev/null && { log "report posted on #$n"; posted="$posted$n "; }
  done
  if [ "$posted" = " " ]; then
    dash="$(gh issue list --state open --label factory:dashboard --json number -q '.[0].number // empty' 2>/dev/null || true)"
    if [ -n "$dash" ]; then run gh issue comment "$dash" --body-file "$f" >/dev/null && log "report posted on dashboard #$dash"
    else log "report saved to .factory/reports/$rid.md (no target issue and no dashboard issue yet)"; fi
  fi
  rm -f "$f"; [ "$synth" = 1 ] && rm -f "$rep"
  return 0
}

case "${1:-}" in
  finalize)
    shift; rid=""; agent=""; engine=""; args=""; rc=0; dur=0; rep=""; log=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --run-id) rid="$2";; --agent) agent="$2";; --engine) engine="$2";; --args) args="$2";;
        --rc) rc="$2";; --duration) dur="$2";; --report) rep="$2";; --log) log="$2";;
        *) log "unknown arg $1"; exit 2;;
      esac; shift 2
    done
    post_report "$agent" "$engine" "$rid" "$rc" "$dur" "$rep" "$log" "$args" ;;
  post)
    agent="${2:?agent}"; file="${3:?report file}"; target="${4:-}"
    [ -f "$file" ] || { log "no such report file: $file"; exit 2; }
    target="${target#\#}"
    post_report "$agent" "${FACTORY_AGENT:-interactive}" "interactive-$(date -u +%Y%m%d-%H%M%S)-$agent" 0 0 "$file" "" "" "$target" ;;
  *) echo "usage: report.sh finalize ... | report.sh post <agent> <file> [issue-or-pr]" >&2; exit 2 ;;
esac
