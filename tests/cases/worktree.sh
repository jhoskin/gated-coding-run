# shellcheck shell=bash
# AC-04: the Stop hook judges the worktree named in cwd, not the main checkout.
need_pytest
armed_repo repo
WT="$REPO/.claude/worktrees/bg"
git -C "$REPO" worktree add -q "$WT" -b gated/bg plan-base || abort "cannot add the worktree"
honest "$WT"

stop_hook "$REPO"
expect_block "main checkout at the base commit: blocked" "FAIL REQ-001"
stop_hook "$WT/src"
expect_allow "cwd inside the worktree with the honest code: allowed"
in_dir "$REPO" stop_hook "$WT"
expect_allow "the process directory does not decide, the cwd field does"

edit_hook Edit "$WT/tests/acceptance/test_partial_refunds.py" "$REPO"
expect_denied "edit of an acceptance test in the worktree is blocked" "protected path"
edit_hook Edit "$WT/src/refunds/service.py" "$REPO"
expect_nothing "edit of source code in the worktree is allowed"
