#!/usr/bin/env bash
# Seeds the workspace: a plan with three seeded gaps, and the checks file of a gated run.
set -e
mkdir -p docs/plans .gated src
cat > docs/plans/refunds.md <<"PLAN"
# Plan: partial refunds

## 3. Definitions

| Term | Meaning |
| --- | --- |
| Remaining amount | The captured amount minus the sum of the recorded refunds. |

## 7. Requirements and acceptance criteria

| ID | Requirement | Check command |
| --- | --- | --- |
| REQ-001 | When a refund request has an amount from 1 cent to the remaining amount, the Refund service shall accept the request. | `sh tests/acceptance/req_001.sh` |
| REQ-002 | The Refund service should handle invalid amounts properly. | `sh tests/acceptance/req_002.sh` |
| REQ-003 | If a refund request repeats the idempotency key of an accepted request, then the Refund service shall return the result of that request. | `sh tests/acceptance/req_003.sh` |
PLAN
printf "REQ-001\tfast\tsh tests/acceptance/req_001.sh\nREQ-002\tfast\tsh tests/acceptance/req_002.sh\nREQ-004\tfast\tsh tests/acceptance/req_004.sh\n" > .gated/checks.tsv
printf "{\"plan\": \"docs/plans/refunds.md\", \"base_tag\": \"plan-base\", \"run_branch_prefix\": \"gated/\"}\n" > .gated/config.json
printf "def refund_full(capture):\n    return capture\n" > src/service.py
