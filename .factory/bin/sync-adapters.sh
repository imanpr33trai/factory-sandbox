#!/usr/bin/env bash
# Generate, from .factory/agents/*.md:
#   slash commands   .claude/commands/factory-<n>.md   .opencode/commands/factory-<n>.md
#   native subagents .claude/agents/factory-<n>.md     .opencode/agents/factory-<n>.md
# Re-run after editing prompts. (Codex reads AGENTS.md and uses run-agent.sh.)
source "$(dirname "$0")/lib.sh"
mkdir -p "$ROOT/.claude/commands" "$ROOT/.claude/agents" "$ROOT/.opencode/commands" "$ROOT/.opencode/agents"
for f in "$FACTORY_DIR"/agents/*.md; do
  n="$(basename "$f" .md)"
  desc="$(sed -n 's/^description: //p' "$f" | head -1)"; desc="${desc#\"}"; desc="${desc%\"}"
  args="$(sed -n 's/^args: //p' "$f" | head -1 | tr -d '"')"
  q() { printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }   # YAML double-quoted string
  qdesc="$(q "$desc")"; qargs="$(q "$args")"; qsub="$(q "$desc (software factory agent)")"
  if [ "$n" = guide ]; then
    tail_cmd="Answer in chat. No report needed."
    tail_sub="Answer in chat. No report is needed."
  else
    tail_cmd="When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post $n <file> [issue-or-pr-number]"
    tail_sub="$tail_cmd
Return a three-line summary and the comment URL."
  fi
  cmd_body="Act as the factory \"$n\" agent. Read AGENTS.md, then follow .factory/agents/$n.md exactly.
Arguments: \$ARGUMENTS
$tail_cmd"
  sub_body="You are the factory \"$n\" subagent.
1. Read AGENTS.md, then follow .factory/agents/$n.md exactly.
2. Work in the current repository; use only .factory/bin scripts and gh for GitHub side effects.
3. $tail_sub"
  printf -- '---\ndescription: %s\nargument-hint: %s\n---\n%s\n' "$qdesc" "$qargs" "$cmd_body" > "$ROOT/.claude/commands/factory-$n.md"
  printf -- '---\ndescription: %s\n---\n%s\n' "$qdesc" "$cmd_body" > "$ROOT/.opencode/commands/factory-$n.md"
  tools=""; perm=""
  if [ "$n" = reviewer ]; then tools=$'tools: Read, Grep, Glob, Bash\n'; perm=$'permission:\n  edit: deny\n'; fi
  printf -- '---\nname: factory-%s\ndescription: %s\n%s---\n%s\n' "$n" "$qsub" "$tools" "$sub_body" > "$ROOT/.claude/agents/factory-$n.md"
  printf -- '---\ndescription: %s\nmode: subagent\n%s---\n%s\n' "$qsub" "$perm" "$sub_body" > "$ROOT/.opencode/agents/factory-$n.md"
done
log "adapters synced: $(ls "$FACTORY_DIR"/agents/*.md | wc -l | tr -d ' ') agents -> commands and subagents"
