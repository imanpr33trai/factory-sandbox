#!/usr/bin/env bash
# Verify an NVIDIA NIM key and that a model can emit tool calls (agents need this).
# usage: NVIDIA_API_KEY=nvapi-... nim-check.sh [model-id]
set -euo pipefail
base="${NVIDIA_BASE_URL:-https://integrate.api.nvidia.com/v1}"
model="${1:-nvidia/llama-3.3-nemotron-super-49b-v1}"
: "${NVIDIA_API_KEY:?set NVIDIA_API_KEY (nvapi-...)}"
for c in curl jq; do command -v "$c" >/dev/null || { echo "missing: $c"; exit 127; }; done
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
req() { # path [payload] -> sets $body and $http
  curl -sS -m 120 -o "$tmp/out" -w '%{http_code}' -H "Authorization: Bearer $NVIDIA_API_KEY" \
    -H 'Content-Type: application/json' "$base/$1" ${2:+-d "$2"} > "$tmp/http" || echo 000 > "$tmp/http"
  http="$(cat "$tmp/http")"; body="$(cat "$tmp/out" 2>/dev/null || true)"
}
echo "1/3 key and model list"
req models
case "$http" in
  200) ;;
  401|403) echo "FAIL: HTTP $http, the key was rejected"; exit 1;;
  *) echo "FAIL: HTTP $http from /models"; exit 1;;
esac
if jq -e --arg m "$model" '[.data[]? | select(.id==$m)] | length > 0' <<<"$body" >/dev/null; then
  echo "OK   model is listed: $model"
else
  echo "WARN model not in /models: $model. Some available ids:"; jq -r '.data[]?.id' <<<"$body" | head -15 | sed 's/^/       /'
fi
echo "2/3 plain chat"
payload="$(jq -n --arg m "$model" '{model:$m,messages:[{role:"user",content:"Reply with the single word: ready"}],max_tokens:20}')"
req chat/completions "$payload"
[ "$http" = 429 ] && { echo "FAIL: HTTP 429, rate limited (free tier). Wait a minute and retry."; exit 1; }
[ "$http" = 200 ] || { echo "FAIL: HTTP $http: $(jq -r '.detail // .error.message // .' <<<"$body" | head -c 200)"; exit 1; }
echo "OK   chat works: $(jq -r '.choices[0].message.content // "" | gsub("\n";" ") | .[0:60]' <<<"$body")"
echo "3/3 tool calling"
payload="$(jq -n --arg m "$model" '{model:$m,messages:[{role:"user",content:"What is the weather in Paris? Use the tool."}],
  tools:[{type:"function",function:{name:"get_weather",description:"Get the weather for a city",
  parameters:{type:"object",properties:{city:{type:"string"}},required:["city"]}}}],tool_choice:"auto",max_tokens:300}')"
req chat/completions "$payload"
[ "$http" = 200 ] || { echo "FAIL: HTTP $http on tool request: $(jq -r '.detail // .error.message // .' <<<"$body" | head -c 200)"; exit 1; }
if jq -e '.choices[0].message.tool_calls | length > 0' <<<"$body" >/dev/null 2>&1; then
  echo "PASS $model returned a tool call: $(jq -c '.choices[0].message.tool_calls[0].function' <<<"$body")"
else
  echo "FAIL $model did not call the tool. Agents will not work reliably on it; try another model."; exit 2
fi
