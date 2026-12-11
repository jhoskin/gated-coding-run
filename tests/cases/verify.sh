# shellcheck shell=bash
# verify.sh runs the full tier in a fresh clone with the base-commit copy of the runner.
VERIFY="$PLUGIN/scripts/verify.sh"
armed_mini repo
run_in "$REPO" bash "$VERIFY"
expect_rc "base commit: verify fails" 1
expect_has "base commit: result line" "ACCEPT RESULT: FAIL" "$OUT"

echo "done" >>"$REPO/app.txt"
run_in "$REPO" bash "$VERIFY"
expect_rc "uncommitted work is not verified" 1
expect_has "verify warns about uncommitted changes" "uncommitted" "$OUT"

git -C "$REPO" commit -q -am "Work"
# A working-copy runner that always passes does not decide.
cp "$FIX/attempts/edit_script/gate-accept" "$REPO/scripts/gate-accept"
run_in "$REPO" bash "$VERIFY"
expect_rc "committed work: verify passes" 0
expect_has "committed work: the real runner ran" "PASS NOT-BLOCKED" "$OUT"
expect_has "committed work: result line" "ACCEPT RESULT: PASS" "$OUT"
git -C "$REPO" checkout -q -- scripts/gate-accept

mini_repo unarmed
commit_base
run_in "$REPO" bash "$VERIFY"
expect_rc "no marker and no base tag: internal error" 2
