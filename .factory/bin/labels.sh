#!/usr/bin/env bash
# Label changes through the REST API. Needs only `repo` (classic token) or Issues: write (fine-grained).
# `gh issue edit` / `gh pr edit` resolve extra metadata over GraphQL, which can demand read:org or project scopes.
# usage: labels.sh add <n> <a,b>   |   labels.sh rm <n> <a,b>   |   labels.sh list <n>      (n = issue or PR number)
source "$(dirname "$0")/lib.sh"
op="${1:?add|rm|list}"; n="${2:?issue or PR number}"; csv="${3:-}"
case "$op" in
  list) gh api "repos/{owner}/{repo}/issues/$n/labels" --paginate -q '.[].name' ;;
  add)
    [ -n "$csv" ] || exit 0
    args=(); IFS=',' read -ra L <<<"$csv"
    for l in "${L[@]}"; do [ -n "$l" ] && args+=(-f "labels[]=$l"); done
    [ "${#args[@]}" -gt 0 ] || exit 0
    run gh api -X POST "repos/{owner}/{repo}/issues/$n/labels" "${args[@]}" >/dev/null ;;
  rm)
    IFS=',' read -ra L <<<"$csv"
    for l in "${L[@]}"; do
      [ -n "$l" ] || continue
      enc="$(jq -rn --arg l "$l" '$l | @uri')"
      run gh api -X DELETE "repos/{owner}/{repo}/issues/$n/labels/$enc" >/dev/null 2>&1 || true   # 404 = label not on the issue
    done ;;
  *) echo "usage: labels.sh add|rm|list <n> [labels]" >&2; exit 2 ;;
esac
