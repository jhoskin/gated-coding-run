# shellcheck shell=bash
# AC-08: setup is idempotent. A second run changes no file.
SETUP="$PLUGIN/scripts/setup.sh"
R="$T/target"
mkdir -p "$R/src"
( cd "$R" && _init_repo && echo x >src/a.txt && git add -A && git commit -q -m one ) || abort "cannot build $R"

snapshot() {   # the file list, with a checksum and the executable bit of each file
  ( cd "$R" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do
      x=-; [ -x "$f" ] && x=x
      printf '%s %s %s\n' "$f" "$x" "$(cksum <"$f")"
    done )
}

run_in "$R" bash "$SETUP" --plan docs/plans/feature.md
expect_rc "first run: exit code 0" 0
for f in .gated/checks.tsv .gated/protected.txt .gated/config.json scripts/gate-accept .github/workflows/gated-accept.yml; do
  if [ -f "$R/$f" ]; then pass "first run: wrote $f"; else flunk "first run: $f is missing"; fi
done
if [ -e "$R/.claude" ]; then flunk "setup wrote under .claude/"; else pass "setup wrote no deny rule"; fi
expect_eq "config: plan path" "docs/plans/feature.md" "$("$REAL_JQ" -r .plan "$R/.gated/config.json")"
expect_eq "config: base tag" "plan-base" "$("$REAL_JQ" -r .base_tag "$R/.gated/config.json")"
expect_eq "config: run branch prefix" "gated/" "$("$REAL_JQ" -r .run_branch_prefix "$R/.gated/config.json")"
expect_eq "config: stop timeout" 300 "$("$REAL_JQ" -r .stop_timeout_seconds "$R/.gated/config.json")"
expect_has "protected.txt: the plan directory" "docs/plans/" "$(cat "$R/.gated/protected.txt")"
expect_has "protected.txt: the acceptance test directory" "tests/acceptance/" "$(cat "$R/.gated/protected.txt")"
expect_has "protected.txt: a harness file name" "conftest.py" "$(cat "$R/.gated/protected.txt")"
if cmp -s "$PLUGIN/bin/gate-accept" "$R/scripts/gate-accept"; then pass "the runner is a copy of bin/gate-accept"; else flunk "the runner differs from bin/gate-accept"; fi
expect_has "workflow: the base tag" "plan-base" "$(cat "$R/.github/workflows/gated-accept.yml")"
expect_has "workflow: the run prefix" "gated/" "$(cat "$R/.github/workflows/gated-accept.yml")"
expect_has "workflow: full history" "fetch-depth: 0" "$(cat "$R/.github/workflows/gated-accept.yml")"

before="$(snapshot)"
sleep 1   # so that a rewritten file gets a later modification time
: >"$T/stamp"
sleep 1
run_in "$R" bash "$SETUP" --plan docs/plans/feature.md
expect_rc "second run: exit code 0" 0
expect_eq "second run: same files, content, and modes" "$before" "$(snapshot)"
expect_eq "second run: no file or directory was written" "" "$(cd "$R" && find . -path ./.git -prune -o -newer "$T/stamp" -print)"

# Owner edits survive a later run.
echo "custom/" >>"$R/.gated/protected.txt"
printf 'REQ-001\tfast\ttrue\n' >>"$R/.gated/checks.tsv"
run_in "$R" bash "$SETUP" --plan docs/plans/feature.md
expect_has "a later run keeps an edit to protected.txt" "custom/" "$(cat "$R/.gated/protected.txt")"
expect_has "a later run keeps an edit to checks.tsv" "REQ-001" "$(cat "$R/.gated/checks.tsv")"

# Options, and the limit on the watchdog.
run_in "$R" bash "$SETUP" --plan docs/plans/other.md --base-tag other-base --run-prefix joh/gated- --turn-cap 25
expect_rc "options: exit code 0" 0
expect_eq "options: plan" "docs/plans/other.md" "$("$REAL_JQ" -r .plan "$R/.gated/config.json")"
expect_eq "options: base tag" "other-base" "$("$REAL_JQ" -r .base_tag "$R/.gated/config.json")"
expect_eq "options: run prefix" "joh/gated-" "$("$REAL_JQ" -r .run_branch_prefix "$R/.gated/config.json")"
expect_eq "options: turn cap" 25 "$("$REAL_JQ" -r .turn_cap "$R/.gated/config.json")"
"$REAL_JQ" '.stop_timeout_seconds = 900' "$R/.gated/config.json" >"$T/cfg" && cat "$T/cfg" >"$R/.gated/config.json"
run_in "$R" bash "$SETUP"
expect_fails "a stop timeout above 840 is rejected"
expect_has "the message names the limit" "840" "$OUT"

# Refusals.
mkdir -p "$T/nogit"
run_in "$T/nogit" bash "$SETUP" --plan docs/plans/feature.md
expect_fails "setup refuses outside a git repository"
mkdir -p "$R/.git/gated-run"
printf 'tag=plan-base\nsha=%s\n' "$(git -C "$R" rev-parse HEAD)" >"$R/.git/gated-run/armed"
run_in "$R" bash "$SETUP" --plan docs/plans/feature.md
expect_fails "setup refuses while the repository is armed"
