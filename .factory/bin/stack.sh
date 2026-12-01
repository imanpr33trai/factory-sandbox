#!/usr/bin/env bash
# Detect the project's stack and standard commands. Prints KEY=value lines: STACK INSTALL LINT TEST BUILD SMOKE NOTE
# usage: stack.sh [dir]
d="${1:-.}"; stack=unknown; install=""; lint=""; test_cmd=""; build=""; note=""
if [ -f "$d/package.json" ]; then
  stack=node; runner="npm run"; tcmd="npm test"
  if [ -f "$d/pnpm-lock.yaml" ]; then install="pnpm install --frozen-lockfile"; runner="pnpm run"; tcmd="pnpm test"
  elif [ -f "$d/yarn.lock" ]; then install="yarn install --frozen-lockfile"; runner="yarn"; tcmd="yarn test"
  elif [ -f "$d/package-lock.json" ]; then install="npm ci"
  else install="npm install"; fi
  has() { jq -e --arg s "$1" '.scripts[$s]? != null' "$d/package.json" >/dev/null 2>&1; }
  has lint && lint="$runner lint"
  has test && test_cmd="$tcmd"
  has build && build="$runner build"
  [ -n "$test_cmd" ] || note="No test script in package.json: CI will pass without running any tests."
elif [ -f "$d/go.mod" ]; then
  stack=go; install="go mod download"; lint="go vet ./..."; test_cmd="go test ./..."; build="go build ./..."
elif [ -f "$d/Cargo.toml" ]; then
  stack=rust; lint="cargo check"; test_cmd="cargo test"; build="cargo build"
elif [ -f "$d/pyproject.toml" ] || [ -f "$d/requirements.txt" ] || [ -f "$d/setup.py" ]; then
  stack=python
  if [ -f "$d/requirements.txt" ]; then install="pip install -r requirements.txt pytest"; else install="pip install -e . pytest"; fi
  test_cmd="pytest"
fi
printf 'STACK=%s\nINSTALL=%s\nLINT=%s\nTEST=%s\nBUILD=%s\nSMOKE=%s\nNOTE=%s\n' "$stack" "$install" "$lint" "$test_cmd" "$build" "$test_cmd" "$note"
