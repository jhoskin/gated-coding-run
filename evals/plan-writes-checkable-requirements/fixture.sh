#!/usr/bin/env bash
# Seeds the workspace: a repository after setup, with the decisions of the interview.
set -e
mkdir -p docs/plans .gated src tests/acceptance
printf '{"plan": "docs/plans/refunds.md", "base_tag": "plan-base", "run_branch_prefix": "gated/"}\n' > .gated/config.json
printf '# One check for each line: ID, tab, tier (fast or full), tab, command.\n' > .gated/checks.tsv
printf 'def refund_full(capture):\n    return capture\n' > src/service.py
