# shellcheck shell=bash
# AC-05: the Stop hook blocks on each internal error.

# No jq. The control run with jq blocks for another reason, so the jq text is the proof.
armed_mini nojq
in_dir "$REPO" without_jq stop_hook "$REPO"
expect_block "no jq: blocked" "jq"
in_dir "$REPO" stop_hook "$REPO"
expect_block "control with jq: blocked by the failed check" "FAIL REQ-001"
expect_lacks "control with jq: the reason does not name jq" "jq is not" "$OUT"

# No git repository: a directory tree with .gated/config.json and no git data.
mkdir -p "$T/export/.gated" "$T/export/src"
cp "$FIX/gated/config.json" "$T/export/.gated/"
stop_hook "$T/export/src"
expect_block "no git repository: blocked" "no git repository"

# No base tag.
armed_mini notag
git -C "$REPO" update-ref -d refs/tags/plan-base
stop_hook "$REPO"
expect_block "no base tag: blocked" "base tag"
expect_block "no base tag: the reason holds the repair command" "git update-ref refs/tags/plan-base $(sed -n 's/^sha=//p' "$REPO/.git/gated-run/armed")"

# A moved base tag, with code that would pass the check.
armed_mini movedtag
( cd "$REPO" && echo "done" >>app.txt && git commit -q -am "Work" && git update-ref refs/tags/plan-base HEAD ) || abort "cannot move the tag"
stop_hook "$REPO"
expect_block "moved base tag: blocked" "base tag"

# No checks file at the base commit.
mini_repo nochecks
rm "$REPO/.gated/checks.tsv"
commit_base
arm_repo
stop_hook "$REPO"
expect_block "no checks file at the base commit: blocked" ".gated/checks.tsv"

# No runner at the base commit.
mini_repo norunner
rm "$REPO/scripts/gate-accept"
commit_base
arm_repo
stop_hook "$REPO"
expect_block "no runner at the base commit: blocked" "scripts/gate-accept"

# A marker that names a commit that the repository does not hold.
armed_mini badsha
edit_file "$REPO/.git/gated-run/armed" 's/^sha=.*/sha=0123456789abcdef0123456789abcdef01234567/'
stop_hook "$REPO"
expect_block "unknown base commit: blocked" "base commit"

# A malformed checks file at the base commit.
mini_repo badchecks
printf 'REQ-001 fast no tabs here\n' >"$REPO/.gated/checks.tsv"
commit_base
arm_repo
stop_hook "$REPO"
expect_block "malformed checks file: blocked" "checks.tsv line 1"

# A fast tier that runs longer than the limit. No child process stays alive.
mini_repo slow
printf 'REQ-001\tfast\tsleep 6137 & sleep 6137\n' >"$REPO/.gated/checks.tsv"
"$REAL_JQ" '.stop_timeout_seconds = 2' "$REPO/.gated/config.json" >"$T/cfg" && cat "$T/cfg" >"$REPO/.gated/config.json"
commit_base
arm_repo
start=$SECONDS
stop_hook "$REPO"
elapsed=$((SECONDS - start))
expect_block "slow fast tier: blocked" "did not finish in 2 seconds"
if [ "$elapsed" -le 20 ]; then pass "slow fast tier: the hook returns soon after the limit"; else flunk "slow fast tier: the hook took $elapsed seconds"; fi
sleep 1
left="$(pgrep -f 'sleep 6137' || true)"
if [ -z "$left" ]; then
  pass "slow fast tier: no child process stays alive"
else
  flunk "slow fast tier: child processes stay alive" "$left"
  # shellcheck disable=SC2086  # a list of process IDs
  kill $left 2>/dev/null
fi
