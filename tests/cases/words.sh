# shellcheck shell=bash
# gate-words prints each requirement line that holds a word to avoid.
WORDS="$PLUGIN/bin/gate-words"
run_in "$PLUGIN" bash "$WORDS" "$FIX/draft-requirements.md"
expect_rc "first draft: exit code 1" 1
expect_eq "first draft: four requirement lines" 4 "$(printf '%s\n' "$OUT" | grep -c 'REQ-')"
expect_has "first draft: line numbers" "6:- REQ-001" "$OUT"
run_in "$PLUGIN" bash "$WORDS" "$FIX/project/docs/plans/partial-refunds.md"
expect_rc "approved plan: exit code 0" 0
expect_eq "approved plan: no output" "" "$OUT"
run_in "$PLUGIN" bash "$WORDS"
expect_rc "no argument: usage error" 2
