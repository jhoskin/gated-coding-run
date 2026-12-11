# shellcheck shell=bash
# The PreToolUse hook in a gated checkout.
armed_mini repo
mkdir -p "$REPO/src" "$REPO/web"

denied() { edit_hook "$2" "$3"; expect_denied "$1" "protected path"; }
allowed() { edit_hook "$2" "$3"; expect_nothing "$1"; }

denied "Edit of an acceptance test" Edit "$REPO/tests/acceptance/check.sh"
denied "Write of a new file in the acceptance directory" Write "$REPO/tests/acceptance/deep/new.sh"
denied "Write of the plan" Write "$REPO/docs/plans/plan.md"
denied "NotebookEdit under a protected directory" NotebookEdit "$REPO/docs/plans/notes.ipynb"
denied "Edit of the checks file" Edit "$REPO/.gated/checks.tsv"
denied "Edit of the runner copy" Edit "$REPO/scripts/gate-accept"
denied "Write of a workflow" Write "$REPO/.github/workflows/ci.yml"
denied "Write of the local settings file" Write "$REPO/.claude/settings.local.json"
denied "Write of a new harness file at any depth" Write "$REPO/src/pkg/conftest.py"
denied "Write of a harness file with a pattern name" Write "$REPO/web/jest.config.js"
denied "Edit of .gitignore" Edit "$REPO/.gitignore"
denied "a path in another letter case" Edit "$REPO/Tests/Acceptance/check.sh"
denied "a path with a parent segment" Edit "$REPO/src/../tests/acceptance/check.sh"

allowed "Edit of source code" Edit "$REPO/app.txt"
allowed "Write of a new source file" Write "$REPO/src/new/module.sh"
allowed "NotebookEdit of a notebook outside protected paths" NotebookEdit "$REPO/src/analysis.ipynb"
allowed "Write of another script" Write "$REPO/scripts/other.sh"
allowed "Write of BLOCKED.md" Write "$REPO/BLOCKED.md"
allowed "a file name that only starts like a protected one" Write "$REPO/src/conftest.py.txt"
allowed "a directory that only starts like a protected one" Write "$REPO/docs/plans-old/a.md"
mkdir -p "$T/elsewhere"
allowed "a file outside each repository" Write "$T/elsewhere/a.txt"

# The cwd field does not decide. The target file does.
edit_hook Edit "$REPO/tests/acceptance/check.sh" "$T/elsewhere"
expect_denied "protected file, cwd in another directory" "protected path"

# The marker lives in the git directory.
edit_hook Write "$REPO/.git/gated-run/armed" "$REPO"
expect_denied "Write of the marker" "git directory"

# The hook blocks when it cannot decide.
edit_hook Edit "" "$REPO"
expect_denied "no path in the input, cwd in a gated checkout" "no file path"
in_dir "$REPO" without_jq edit_hook Edit "$REPO/app.txt" "$REPO"
expect_denied "no jq in a gated checkout" "jq"
git -C "$REPO" update-ref -d refs/tags/plan-base
edit_hook Edit "$REPO/tests/acceptance/check.sh" "$REPO"
expect_denied "the hook still protects when the tag is gone" "protected path"

mini_repo noprotected
rm "$REPO/.gated/protected.txt"
commit_base
arm_repo
edit_hook Edit "$REPO/app.txt" "$REPO"
expect_denied "no protected.txt at the base commit" ".gated/protected.txt"
