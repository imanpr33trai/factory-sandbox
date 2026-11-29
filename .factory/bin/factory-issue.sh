#!/usr/bin/env bash
# Create an issue unless an open one with the same title exists. Prints the issue number.
# usage: factory-issue.sh --title T --body-file F --labels "a,b"
source "$(dirname "$0")/lib.sh"
title=""; body=""; labels=""
while [ $# -gt 0 ]; do
  case "$1" in
    --title) title="$2"; shift 2;;
    --body-file) body="$2"; shift 2;;
    --labels) labels="$2"; shift 2;;
    *) log "unknown arg $1"; exit 2;;
  esac
done
[ -n "$title" ] && [ -f "$body" ] || { log "need --title and --body-file"; exit 2; }
existing="$(gh issue list --state open --limit 200 --search "in:title $title" --json number,title \
  | jq -r --arg t "$title" 'map(select(.title==$t))[0].number // empty')"
if [ -n "$existing" ]; then log "duplicate of #$existing, not creating"; echo "$existing"; exit 0; fi
args=(--title "$title" --body-file "$body")
[ -n "$labels" ] && args+=(--label "$labels")
if [ "${FACTORY_DRY_RUN:-0}" = 1 ]; then log "DRY: gh issue create ${args[*]}"; echo 0; exit 0; fi
url="$(gh issue create "${args[@]}")"
log "created $url"
basename "$url"
