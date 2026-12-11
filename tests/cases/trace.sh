# shellcheck shell=bash
# AC-07: gate-trace reports each requirement without a check and each check without a requirement.
TRACE="$PLUGIN/bin/gate-trace"
mkdir -p "$T/p/.gated"
cat >"$T/p/plan.md" <<'PLAN'
# Plan

| ID | Requirement |
| --- | --- |
| REQ-001 | The service shall accept the request. |
| REQ-002 | The service shall reject the request. |

- REQ-001: Given a request, then it is accepted.
PLAN
printf '# ID\ttier\tcommand\nREQ-002\tfast\ttrue\nREQ-003\tfast\ttrue\nREQ-002-MORE\tfull\ttrue\nREGRESSION\tfull\ttrue\n' >"$T/p/.gated/checks.tsv"

run_in "$T/p" bash "$TRACE" plan.md
expect_rc "gaps: exit code 1" 1
expect_has "requirement without a check" "No check for REQ-001" "$OUT"
expect_has "check without a requirement" "No requirement for check REQ-003" "$OUT"
expect_lacks "a traced requirement is not reported" "REQ-002" "$OUT"
expect_lacks "a check with no requirement ID is not reported" "REGRESSION" "$OUT"
expect_eq "one line for each gap" 2 "$(printf '%s\n' "$OUT" | grep -c .)"

printf 'REQ-001\tfast\ttrue\nREQ-002\tfull\ttrue\n' >"$T/p/checks-ok.tsv"
run_in "$T/p" bash "$TRACE" plan.md checks-ok.tsv
expect_rc "no gap: exit code 0" 0
expect_eq "no gap: no output" "" "$OUT"

run_in "$T/p" bash "$TRACE"
expect_rc "no argument: usage error" 2
run_in "$T/p" bash "$TRACE" missing.md
expect_rc "missing plan file: error" 2
