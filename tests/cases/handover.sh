# shellcheck shell=bash
# handover.sh: the proof that new tests fail, the base commit, the tag, the marker, and the deny rules.
need_pytest
HANDOVER="$PLUGIN/scripts/handover.sh"
new_repo repo
MARKER="$REPO/.git/gated-run/armed"
head0="$(git -C "$REPO" rev-parse HEAD)"

run_in "$REPO" bash "$HANDOVER" --branch feature/partial-refunds
expect_fails "a branch without the run prefix is refused"
expect_has "the message names the prefix" "gated/" "$OUT"

# The check phase changes nothing.
run_in "$REPO" bash "$HANDOVER" --branch gated/partial-refunds
expect_rc "check phase: exit code 0" 0
expect_has "check phase: a new test fails at HEAD" "REQ-001" "$OUT"
expect_has "check phase: lists the files to commit" "tests/acceptance/test_partial_refunds.py" "$OUT"
expect_eq "check phase: no commit" "$head0" "$(git -C "$REPO" rev-parse HEAD)"
expect_eq "check phase: still on main" main "$(git -C "$REPO" branch --show-current)"
if [ -e "$MARKER" ]; then flunk "check phase wrote the marker"; else pass "check phase: no marker"; fi

# A check that passes at HEAD and is not in pass_at_base stops the handover.
"$REAL_JQ" '.pass_at_base = []' "$REPO/.gated/config.json" >"$T/cfg" && cat "$T/cfg" >"$REPO/.gated/config.json"
run_in "$REPO" bash "$HANDOVER" --branch gated/partial-refunds --commit --session plan-session
expect_fails "a check that passes at HEAD and is not listed stops the handover"
expect_has "the message names the check" "REQ-007" "$OUT"
expect_eq "no commit after a stopped handover" "$head0" "$(git -C "$REPO" rev-parse HEAD)"
cp "$FIX/gated/config.json" "$REPO/.gated/config.json"

# A trace gap stops the handover.
printf 'REQ-009\tfast\ttrue\n' >>"$REPO/.gated/checks.tsv"
run_in "$REPO" bash "$HANDOVER" --branch gated/partial-refunds
expect_fails "a trace gap stops the handover"
expect_has "the message names the gap" "No requirement for check REQ-009" "$OUT"
cp "$FIX/gated/checks.tsv" "$REPO/.gated/checks.tsv"

# The commit phase. The owner has a local settings file with rules of their own.
mkdir -p "$REPO/.claude"
printf '{"permissions":{"allow":["Bash(ls *)"],"deny":["Edit(/secrets/**)","Edit(/.github/**)"]}}\n' >"$REPO/.claude/settings.local.json"
run_in "$REPO" bash "$HANDOVER" --branch gated/partial-refunds --commit --session plan-session
expect_rc "commit phase: exit code 0" 0
base="$(git -C "$REPO" rev-parse HEAD)"
expect_eq "on the run branch" gated/partial-refunds "$(git -C "$REPO" branch --show-current)"
expect_eq "main does not hold the base commit" "$head0" "$(git -C "$REPO" rev-parse main)"
expect_eq "the base tag points at the base commit" "$base" "$(git -C "$REPO" rev-parse 'refs/tags/plan-base^{commit}')"
expect_has "marker: tag" "tag=plan-base" "$(cat "$MARKER" 2>&1)"
expect_has "marker: commit" "sha=$base" "$(cat "$MARKER" 2>&1)"
expect_has "marker: the free stop" "free_stop=plan-session" "$(cat "$MARKER" 2>&1)"
expect_eq "the working tree is clean" "" "$(git -C "$REPO" status --porcelain)"
expect_eq "the base commit holds the runner" blob "$(git -C "$REPO" cat-file -t "$base:scripts/gate-accept" 2>&1)"
deny="$("$REAL_JQ" -r '.permissions.deny[]' "$REPO/.claude/settings.local.json")"
expect_has "deny rule for a directory" "Edit(/tests/acceptance/**)" "$deny"
expect_has "deny rule for a path" "Edit(/scripts/gate-accept)" "$deny"
expect_has "deny rule for a file name" "Edit(**/conftest.py)" "$deny"
expect_has "the owner's deny rule stays" "Edit(/secrets/**)" "$deny"
expect_eq "a rule that was already present is not doubled" 1 "$(printf '%s\n' "$deny" | grep -cF 'Edit(/.github/**)')"
expect_eq "the owner's allow rule stays" "Bash(ls *)" "$("$REAL_JQ" -r '.permissions.allow[0]' "$REPO/.claude/settings.local.json")"
expect_has "prints the push command" "git push" "$OUT"
expect_has "prints the goal text" "/goal Implement docs/plans/partial-refunds.md" "$OUT"
expect_has "the goal text holds the turn cap" "Stop after 40 turns" "$OUT"

# The free stop: one stop for the handover session, then the gate.
stop_hook "$REPO" other-session
expect_block "another session is gated at once" "FAIL REQ-001"
stop_hook "$REPO" plan-session
expect_allow "the handover session gets one free stop"
expect_lacks "the marker no longer holds the free stop" "free_stop" "$(cat "$MARKER")"
stop_hook "$REPO" plan-session
expect_block "the second stop of the handover session is gated" "FAIL REQ-001"

run_in "$REPO" bash "$HANDOVER" --branch gated/partial-refunds --commit --session plan-session
expect_fails "a second handover is refused while armed"
