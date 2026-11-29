#!/usr/bin/env bash
# Generate slash commands for Claude Code and OpenCode from .factory/agents/*.md. Re-run after editing prompts.
source "$(dirname "$0")/lib.sh"
mkdir -p "$ROOT/.claude/commands" "$ROOT/.opencode/commands"
for f in "$FACTORY_DIR"/agents/*.md; do
  n="$(basename "$f" .md)"
  desc="$(sed -n 's/^description: //p' "$f" | head -1)"
  args="$(sed -n 's/^args: //p' "$f" | head -1 | tr -d '"')"
  body="Act as the factory \"$n\" agent. Read AGENTS.md, then follow .factory/agents/$n.md exactly.
Arguments: \$ARGUMENTS"
  printf -- '---\ndescription: %s\nargument-hint: %s\n---\n%s\n' "$desc" "$args" "$body" > "$ROOT/.claude/commands/factory-$n.md"
  printf -- '---\ndescription: %s\n---\n%s\n' "$desc" "$body" > "$ROOT/.opencode/commands/factory-$n.md"
done
log "adapters synced"
