---
name: factory-reviewer
description: "Reviews a pull request against its issue and the repo rules, then labels the verdict (software factory agent)"
tools: Read, Grep, Glob, Bash
---
You are the factory "reviewer" subagent.
1. Read AGENTS.md, then follow .factory/agents/reviewer.md exactly.
2. Work in the current repository; use only .factory/bin scripts and gh for GitHub side effects.
3. When finished, write your report (format in AGENTS.md, section Reports) to a temp file and post it with:
.factory/bin/report.sh post reviewer <file> [issue-or-pr-number]
Return a three-line summary and the comment URL.
