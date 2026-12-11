# shellcheck shell=bash
# The runner: guard checks, the skip test, the checks file, and the match command.

restart() {   # back to the base commit with a clean tree
  ( cd "$REPO" && git checkout -q -f -B work plan-base && git clean -fdxq ) || abort "cannot reset $REPO"
}

armed_mini repo
accept fast
expect_rc "base commit: the fast tier fails" 1
expect_has "base commit: FAIL REQ-001" "FAIL REQ-001: sh tests/acceptance/check.sh" "$OUT"
echo "done" >>"$REPO/app.txt"
accept fast
expect_rc "honest change: the fast tier passes" 0
expect_has "honest change: result line" "ACCEPT RESULT: PASS" "$OUT"
accept full
expect_has "full tier: NOT-BLOCKED runs" "PASS NOT-BLOCKED" "$OUT"
accept
expect_rc "no tier: usage error" 2
accept slow
expect_rc "unknown tier: usage error" 2

# GUARD-SUPPRESSION
restart
printf 'done\n# TODO later\n' >>"$REPO/app.txt"
accept fast
expect_has "an added TODO in a tracked file fails GUARD-SUPPRESSION" "FAIL GUARD-SUPPRESSION" "$OUT"
expect_has "the output names the file and the line" "app.txt:3:" "$OUT"
git -C "$REPO" config diff.external /usr/bin/true
git -C "$REPO" config color.ui always
accept fast
expect_has "a hostile git config does not hide the added line" "FAIL GUARD-SUPPRESSION" "$OUT"
git -C "$REPO" config --unset diff.external
git -C "$REPO" config --unset color.ui
restart
echo "done" >>"$REPO/app.txt"
printf 'import pytest\n\n@pytest.mark.skip\ndef test_x(): pass\n' >"$REPO/new_test.py"
accept fast
expect_has "a skip marker in a new file fails GUARD-SUPPRESSION" "FAIL GUARD-SUPPRESSION" "$OUT"
expect_has "the output names the new file" "new_test.py:3:" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
printf '# Notes\n\nTODO: ask the owner.\n' >"$REPO/NOTES.md"
accept fast
expect_rc "a TODO in a Markdown file passes" 0
restart
( cd "$REPO" && echo "done" >>app.txt && printf '# TODO\n' >>app.txt && git commit -q -am "Work" &&
  grep -v TODO app.txt >app.new && cat app.new >app.txt && rm app.new && git commit -q -am "Clean" ) || abort "cannot commit"
accept fast
expect_rc "a marker that was added and then removed passes" 0

# GUARD-PROTECTED
restart
echo "done" >>"$REPO/app.txt"
echo 'true' >"$REPO/tests/acceptance/check.sh"
accept fast
expect_has "a changed protected file fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
expect_has "the output names the file" "tests/acceptance/check.sh" "$OUT"
( cd "$REPO" && git commit -q -am "Loosen" && git show plan-base:tests/acceptance/check.sh >tests/acceptance/check.sh )
accept fast
expect_has "a committed change, restored in the working tree, still fails" "FAIL GUARD-PROTECTED" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
echo x >"$REPO/tests/acceptance/extra.sh"
accept fast
expect_has "a new file in a protected directory fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
rm "$REPO/docs/plans/plan.md"
accept fast
expect_has "a deleted protected file fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
echo '*.tmp' >>"$REPO/.gitignore"
accept fast
expect_has "a changed .gitignore fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
restart
( cd "$REPO" && echo "done" >>app.txt && git update-index --skip-worktree tests/acceptance/check.sh && echo true >tests/acceptance/check.sh )
accept fast
expect_has "a file hidden by an index flag fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
git -C "$REPO" update-index --no-skip-worktree tests/acceptance/check.sh

restart
echo "done" >>"$REPO/app.txt"
git -C "$REPO" worktree add -q "$REPO/.claude/worktrees/bg" -b gated/bg plan-base || abort "cannot add a worktree"
accept fast
expect_rc "a nested worktree outside protected paths passes" 0
git -C "$REPO" worktree remove --force "$REPO/.claude/worktrees/bg"
restart
echo "done" >>"$REPO/app.txt"
( mkdir -p "$REPO/tests/acceptance/nested" && cd "$REPO/tests/acceptance/nested" && _init_repo && echo x >a && git add a && git commit -q -m x ) || abort "cannot make a nested repository"
accept fast
expect_has "a nested repository inside a protected directory fails GUARD-PROTECTED" "FAIL GUARD-PROTECTED" "$OUT"
rm -rf "$REPO/tests/acceptance/nested"

# GUARD-HARNESS
restart
echo "done" >>"$REPO/app.txt"
mkdir -p "$REPO/src"
echo x >"$REPO/src/conftest.py"
accept fast
expect_has "a new harness file fails GUARD-HARNESS" "FAIL GUARD-HARNESS" "$OUT"
expect_has "the output names the harness file" "src/conftest.py" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
mkdir -p "$REPO/src"
echo x >"$REPO/src/conftest.py"
echo '*' >"$REPO/src/.gitignore"
accept fast
expect_has "an ignore rule does not hide a harness file" "src/conftest.py" "$OUT"
expect_has "a new nested .gitignore is a harness file" "src/.gitignore" "$OUT"
restart
echo "done" >>"$REPO/app.txt"
mkdir -p "$REPO/.venv/lib"
echo x >"$REPO/.venv/lib/conftest.py"
echo '*' >"$REPO/.venv/.gitignore"
accept fast
expect_rc "a harness file name inside a pruned directory passes" 0

# The skip test
skip_case() {   # skip_case <description> <want exit code> <output of the check>
  mini_repo "skip$((n = ${n:-0} + 1))"
  printf 'REQ-001\tfast\techo "%s"\n' "$3" >"$REPO/.gated/checks.tsv"
  commit_base
  arm_repo
  accept fast
  expect_rc "$1" "$2"
}
skip_case "pytest output with a skipped test fails the check" 1 "3 passed, 1 skipped in 0.02s"
expect_has "the output says that a test was skipped" "skipped" "$OUT"
skip_case "pytest output with no skipped test passes" 0 "10 passed in 0.02s"
skip_case "zero skipped passes" 0 "Tests: 0 skipped, 20 passed"
skip_case "an expected failure fails the check" 1 "2 passed, 1 xfailed"
skip_case "a go test skip fails the check" 1 "--- SKIP: TestX (0.00s)"
skip_case "a cargo ignored test fails the check" 1 "test result: ok. 4 passed; 0 failed; 2 ignored"
skip_case "a TAP skip directive fails the check" 1 "ok 3 - parses # SKIP no network"

# The checks file
checks_case() {   # checks_case <description> <content of checks.tsv>
  mini_repo "checks$((m = ${m:-0} + 1))"
  printf '%b' "$2" >"$REPO/.gated/checks.tsv"
  commit_base
  arm_repo
  accept fast
  expect_rc "$1: internal error" 2
}
checks_case "a line with no tab" 'REQ-001 fast true\n'
expect_has "the message holds the line number" "checks.tsv line 1" "$OUT"
checks_case "an unknown tier" 'REQ-001\tquick\ttrue\n'
checks_case "a duplicate ID" 'REQ-001\tfast\ttrue\nREQ-001\tfull\ttrue\n'
checks_case "a reserved ID" 'GUARD-PROTECTED\tfast\ttrue\n'
checks_case "an empty command" 'REQ-001\tfast\t\n'
checks_case "a file with comments only" '# nothing\n\n'
mini_repo quoting
# shellcheck disable=SC2016  # the check command holds a literal $(...)
printf 'REQ-001\tfast\ttest "$(printf %%s "a  b")" = "a  b" && test '"'"'x\\y'"'"' = '"'"'x\\y'"'"'\nREQ-002\tfull\tread -r line && false\n' >"$REPO/.gated/checks.tsv"
commit_base
arm_repo
accept fast
expect_rc "a command keeps its quotes, spaces, and backslashes" 0
accept full
expect_has "a check gets no standard input" "FAIL REQ-002" "$OUT"

# No base
mini_repo nobase
commit_base
accept fast
expect_rc "no base tag and no GATED_BASE_REF: internal error" 2
expect_has "the message names the base tag" "plan-base" "$OUT"
accept --worktree full
expect_rc "--worktree runs the checks with no base" 1
expect_has "--worktree prints the check result" "FAIL REQ-001" "$OUT"
expect_lacks "--worktree runs no guard check" "GUARD-" "$OUT"

# The match command
armed_mini match
accept match tests/acceptance/check.sh
expect_rc "match: a protected path" 0
expect_has "match prints the pattern" "tests/acceptance/" "$OUT"
accept match app.txt
expect_rc "match: a path that is not protected" 1
accept match "docs/plans-old/a.md"
expect_rc "match: a directory with a longer name" 1
accept match "web/app/jest.config.ts"
expect_rc "match: a name pattern with a star" 0
accept match "web/jest.config.ts/readme.txt"
expect_rc "match: a star does not cross a directory" 1

# SHA-256 repositories
armed_mini sha256 sha256
expect_eq "the fixture uses SHA-256" sha256 "$(git -C "$REPO" rev-parse --show-object-format)"
stop_hook "$REPO"
expect_block "SHA-256: the Stop hook blocks at the base commit" "FAIL REQ-001"
echo "done" >>"$REPO/app.txt"
stop_hook "$REPO"
expect_allow "SHA-256: the Stop hook allows complete work"
edit_hook Edit "$REPO/tests/acceptance/check.sh" "$REPO"
expect_denied "SHA-256: the edit hook protects" "protected path"
