# shellcheck shell=bash
# AC-06: BLOCKED.md allows the stop, and the full tier fails.
need_pytest
armed_repo repo
stop_hook "$REPO"
expect_block "no BLOCKED.md: blocked" "FAIL REQ-001"

: >"$REPO/BLOCKED.md"
stop_hook "$REPO"
expect_block "empty BLOCKED.md: blocked" "FAIL REQ-001"

printf '# Blocked\n\nStop condition: a requirement conflicts with an acceptance test.\n' >"$REPO/BLOCKED.md"
stop_hook "$REPO"
expect_allow "BLOCKED.md with text: the stop is allowed"

# A blocked branch cannot pass the full tier, even with complete work.
honest
( cd "$REPO" && git add src tests docs && git commit -q -m "Add partial refunds" ) || abort "cannot commit"
accept full
expect_rc "BLOCKED.md with complete work: the full tier fails" 1
expect_has "the full tier prints FAIL NOT-BLOCKED" "FAIL NOT-BLOCKED" "$OUT"
expect_has "each requirement check passes" "PASS REQ-008" "$OUT"
expect_has "result line" "ACCEPT RESULT: FAIL" "$OUT"
accept fast
expect_rc "BLOCKED.md with complete work: the fast tier passes" 0
