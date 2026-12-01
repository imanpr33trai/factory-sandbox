---
name: "metrics"
description: "Publishes factory metrics to the dashboard issue and a weekly recap"
args: "[weekly]"
---
# Metrics and recap
**Trigger:** daily schedule; weekly on Mondays with argument `weekly`.

1. Find the dashboard: `gh issue list --label factory:dashboard --json number -q '.[0].number'`. If none, create it with `factory-issue.sh --title "Factory dashboard" --labels "factory:dashboard"`.
2. Daily: `.factory/bin/metrics.sh 1`. Weekly: `.factory/bin/metrics.sh 7`, plus a short human-readable recap of merged PRs (`gh pr list --state merged --search "merged:>=<date>"`), open `needs-human` items, and the one metric that moved most.
3. Post it as a comment on the dashboard issue. Keep recaps under 200 words.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
