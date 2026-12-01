#!/usr/bin/env bash
# NVIDIA NIM helper: verify a key and a model, or pick a live model that can call tools.
# usage: NVIDIA_API_KEY=nvapi-... nim-check.sh [model-id]            check one model (3 steps)
#        NVIDIA_API_KEY=nvapi-... nim-check.sh --pick [--write]       try candidates until one passes; print its opencode model string
#        --list                                                        show ranked candidates only
# --write updates opencode.json (provider.nvidia.models and "model"). env: NIM_PREFER (regex to rank first), NIM_TRY (max candidates, default 8)
set -euo pipefail
base="${NVIDIA_BASE_URL:-https://integrate.api.nvidia.com/v1}"
: "${NVIDIA_API_KEY:?set NVIDIA_API_KEY (nvapi-...)}"
for c in curl jq; do command -v "$c" >/dev/null || { echo "missing: $c" >&2; exit 127; }; done
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mode=check; write=0; model=""
for a in "$@"; do case "$a" in --pick) mode=pick ;; --list) mode=list ;; --write) write=1 ;; -*) echo "unknown flag $a" >&2; exit 2 ;; *) model="$a" ;; esac; done

req() { # path [payload] -> sets $body and $http
  curl -sS -m 120 -o "$tmp/out" -w '%{http_code}' -H "Authorization: Bearer $NVIDIA_API_KEY" \
    -H 'Content-Type: application/json' "$base/$1" ${2:+-d "$2"} > "$tmp/http" || echo 000 > "$tmp/http"
  http="$(cat "$tmp/http")"; body="$(cat "$tmp/out" 2>/dev/null || true)"
}
err_of() { jq -r '.detail // .error.message // .title // .' <<<"$body" 2>/dev/null | head -c 160 | tr '\n' ' '; }
chat_payload() { jq -n --arg m "$1" '{model:$m,messages:[{role:"user",content:"Reply with the single word: ready"}],max_tokens:20}'; }
tool_payload() { jq -n --arg m "$1" '{model:$m,messages:[{role:"user",content:"What is the weather in Paris? Use the tool."}],
  tools:[{type:"function",function:{name:"get_weather",description:"Get the weather for a city",
  parameters:{type:"object",properties:{city:{type:"string"}},required:["city"]}}}],tool_choice:"auto",max_tokens:300}'; }

# probe_model <id>: 0 = answers chat and emits a tool call; sets $why otherwise
probe_model() {
  why=""
  req chat/completions "$(chat_payload "$1")"
  case "$http" in
    200) ;;
    429) why="rate limited (HTTP 429)"; return 1 ;;
    404|410) why="model retired or unavailable (HTTP $http)"; return 1 ;;
    *) why="HTTP $http: $(err_of)"; return 1 ;;
  esac
  req chat/completions "$(tool_payload "$1")"
  [ "$http" = 200 ] || { why="tool request failed (HTTP $http: $(err_of))"; return 1; }
  jq -e '.choices[0].message.tool_calls | length > 0' <<<"$body" >/dev/null 2>&1 || { why="did not call the tool"; return 1; }
  return 0
}

# ranked chat-capable candidates from the live /models listing (newest-looking, coding-friendly first)
candidates() {
  req models
  [ "$http" = 200 ] || { echo "FAIL: /models returned HTTP $http (bad key?)" >&2; return 1; }
  jq -r --arg prefer "${NIM_PREFER:-^$}" '
    [.data[]?.id
     | select(test("nemotron|llama|qwen|deepseek|kimi|mistral|devstral|gpt-oss|glm|minimax|granite|gemma|phi"; "i"))
     | select(test("embed|rerank|guard|reward|safety|retriever|parse|tts|asr|riva|clip|diffusion|translate|nv-"; "i") | not)
     | {id: ., score: (
         (if test($prefer; "i") then 500 else 0 end)
         + (if test("coder|code"; "i") then 120 else 0 end)
         + (if test("nemotron.*(super|ultra)"; "i") then 70 else 0 end)
         + ((capture("(?<n>[0-9]+)b"; "i").n // "0" | tonumber | if . > 250 then 250 else . end) / 5)
         + (if test("3\\.[5-9]|[4-9]\\.[0-9]"; "i") then 25 else 0 end)
         - (if test("llama-3\\.1|llama-2|mixtral|vl|vision"; "i") then 15 else 0 end))}]
    | sort_by(-.score) | .[].id' <<<"$body"
}

write_config() { # <id>
  local f="$ROOT/opencode.json" id="$1"
  [ -f "$f" ] || echo '{"$schema":"https://opencode.ai/config.json"}' > "$f"
  jq --arg id "$id" '
    .provider.nvidia //= {npm:"@ai-sdk/openai-compatible", name:"NVIDIA NIM",
      options:{baseURL:"https://integrate.api.nvidia.com/v1", apiKey:"{env:NVIDIA_API_KEY}"}, models:{}}
    | .provider.nvidia.models[$id] = {name:$id, tool_call:true, limit:{context:131072, output:8192}}
    | .model = ("nvidia/" + $id)' "$f" > "$tmp/cfg" && mv "$tmp/cfg" "$f"
  echo "updated $f (model nvidia/$id)" >&2
}

case "$mode" in
  list) candidates ;;
  pick)
    max="${NIM_TRY:-8}"; n=0
    list="$(candidates)" || exit 1
    [ -n "$list" ] || { echo "FAIL: no chat-capable models found in the listing" >&2; exit 1; }
    while IFS= read -r id; do
      n=$((n + 1)); [ "$n" -le "$max" ] || break
      if probe_model "$id"; then
        echo "PASS $id (chat + tool call)" >&2
        [ "$write" = 1 ] && write_config "$id"
        echo "nvidia/$id"; exit 0
      else echo "skip $id: $why" >&2; fi
    done <<<"$list"
    echo "FAIL: none of the top $max candidates passed. Try later (rate limit?) or NIM_TRY=15." >&2; exit 2 ;;
  check)
    model="${model:-$(candidates | head -1)}"
    echo "1/3 key and model list"
    req models
    case "$http" in 200) ;; 401|403) echo "FAIL: HTTP $http, the key was rejected"; exit 1 ;; *) echo "FAIL: HTTP $http from /models"; exit 1 ;; esac
    if jq -e --arg m "$model" '[.data[]? | select(.id==$m)] | length > 0' <<<"$body" >/dev/null; then echo "OK   model is listed: $model"
    else echo "WARN model not in /models: $model. Some available ids:"; jq -r '.data[]?.id' <<<"$body" | head -15 | sed 's/^/       /'; fi
    echo "2/3 plain chat"
    req chat/completions "$(chat_payload "$model")"
    [ "$http" = 429 ] && { echo "FAIL: HTTP 429, rate limited (free tier). Wait a minute and retry."; exit 1; }
    case "$http" in 404|410) echo "FAIL: HTTP $http, this model looks retired. Run: nim-check.sh --pick --write"; exit 1 ;; esac
    [ "$http" = 200 ] || { echo "FAIL: HTTP $http: $(err_of)"; exit 1; }
    echo "OK   chat works: $(jq -r '.choices[0].message.content // "" | gsub("\n";" ") | .[0:60]' <<<"$body")"
    echo "3/3 tool calling"
    req chat/completions "$(tool_payload "$model")"
    [ "$http" = 200 ] || { echo "FAIL: HTTP $http on tool request: $(err_of)"; exit 1; }
    if jq -e '.choices[0].message.tool_calls | length > 0' <<<"$body" >/dev/null 2>&1; then
      echo "PASS $model returned a tool call: $(jq -c '.choices[0].message.tool_calls[0].function' <<<"$body")"
    else echo "FAIL $model did not call the tool. Agents will not work reliably on it; try --pick."; exit 2; fi ;;
esac
