# shellcheck shell=bash
# AC-02: both hooks do nothing outside a gated checkout.
export RUNNER_OPTIONAL=1   # no hook reaches the runner in this case

# 1. A git repository with no .gated directory.
PLAIN="$T/plain"
mkdir -p "$PLAIN/src"
( cd "$PLAIN" && _init_repo && echo x >src/a.txt && git add -A && git commit -q -m one ) || abort "cannot build $PLAIN"
stop_hook "$PLAIN"
expect_nothing "Stop hook, repository without .gated"
edit_hook Edit "$PLAIN/src/a.txt" "$PLAIN"
expect_nothing "Edit hook, repository without .gated"
edit_hook Write "$PLAIN/tests/acceptance/new.py" "$PLAIN"
expect_nothing "Edit hook, new file in a repository without .gated"

# 2. The same repository, and jq cannot run.
in_dir "$PLAIN" without_jq stop_hook "$PLAIN"
expect_nothing "Stop hook, repository without .gated, no jq"
in_dir "$PLAIN" without_jq edit_hook Edit "$PLAIN/src/a.txt" "$PLAIN"
expect_nothing "Edit hook, repository without .gated, no jq"

# 3. A directory that is not a git repository and has no .gated directory.
mkdir -p "$T/nogit"
stop_hook "$T/nogit"
expect_nothing "Stop hook, no git repository and no .gated"
edit_hook Write "$T/nogit/a.txt" "$T/nogit"
expect_nothing "Edit hook, no git repository and no .gated"

# 4. A repository that ran setup (it has .gated/config.json) and has no marker.
new_repo planning
stop_hook "$REPO"
expect_nothing "Stop hook, .gated/config.json and no marker"
edit_hook Edit "$REPO/tests/acceptance/test_partial_refunds.py" "$REPO"
expect_nothing "Edit hook on an acceptance test, no marker"
edit_hook Write "$REPO/docs/plans/partial-refunds.md" "$REPO"
expect_nothing "Write hook on the plan, no marker"

# 5. An armed repository, on a checkout that does not hold the base commit.
commit_base
arm_repo
git -C "$REPO" checkout -q main
stop_hook "$REPO"
expect_nothing "Stop hook, armed repository, checkout on main"
edit_hook Write "$REPO/tests/acceptance/new.py" "$REPO"
expect_nothing "Write hook, armed repository, checkout on main"
