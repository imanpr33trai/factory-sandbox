---
name: "perf"
description: "Watches latency, bundle size and cost against a baseline and files regressions"
args: ""
---
# Perf monitor
**Trigger:** schedule.

1. Run the performance commands listed in AGENTS.md (for example bundle size, Lighthouse, API latency probe). If none are defined, first check whether an open issue already asks to define them (`gh issue list --state open --search "performance commands"`); if one exists, stop without filing. Otherwise file one `type:chore` issue asking a human to define them, then stop.
2. Compare to `.factory/perf-baseline.json` if present (create it on the first run in a draft PR).
3. A regression over 10% on any tracked metric: `factory-issue.sh --title "Perf regression: <metric>" --labels "type:bug,status:ready,source:perf"` with the numbers, the suspected PRs (`gh pr list --state merged --limit 15`), and how to re-measure.

## Report
End every run with a report as defined in AGENTS.md "Reports" (headless runs write it to `$FACTORY_REPORT`; interactive runs post it with `.factory/bin/report.sh post`).
