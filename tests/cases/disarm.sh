# shellcheck shell=bash
# disarm.sh removes the marker and exactly the deny rules that handover added.
HANDOVER="$PLUGIN/scripts/handover.sh"
DISARM="$PLUGIN/scripts/disarm.sh"

# 1. The owner had a local settings file before the handover.
mini_repo own
mkdir -p "$REPO/.claude"
printf '{"permissions":{"allow":["Bash(ls *)"],"deny":["Edit(/secrets/**)","Edit(/.github/**)"]},"model":"x"}\n' >"$REPO/.claude/settings.local.json"
"$REAL_JQ" -S . "$REPO/.claude/settings.local.json" >"$T/before.json"
run_in "$REPO" bash "$HANDOVER" --branch gated/mini --commit --session plan-session
expect_rc "handover: exit code 0" 0
run_in "$REPO" bash "$DISARM"
expect_rc "disarm: exit code 0" 0
if [ -e "$REPO/.git/gated-run/armed" ]; then flunk "the marker is still there"; else pass "the marker is gone"; fi
expect_eq "the settings file is as it was before the handover" "$(cat "$T/before.json")" "$("$REAL_JQ" -S . "$REPO/.claude/settings.local.json")"
expect_has "disarm prints the command that deletes the tag" "git tag -d plan-base" "$OUT"
if git -C "$REPO" rev-parse -q --verify refs/tags/plan-base >/dev/null; then pass "the tag stays"; else flunk "disarm deleted the tag"; fi
stop_hook "$REPO"
expect_nothing "after disarm, the Stop hook does nothing"
edit_hook Edit "$REPO/tests/acceptance/check.sh" "$REPO"
expect_nothing "after disarm, the edit hook does nothing"
run_in "$REPO" bash "$DISARM"
expect_rc "a second disarm is harmless" 0

# 2. No local settings file before the handover.
mini_repo fresh
run_in "$REPO" bash "$HANDOVER" --branch gated/mini --commit --session plan-session
expect_rc "handover without a settings file: exit code 0" 0
if [ -f "$REPO/.claude/settings.local.json" ]; then pass "handover made the settings file"; else flunk "handover made no settings file"; fi
expect_eq "git ignores the settings file" "" "$(git -C "$REPO" status --porcelain)"
run_in "$REPO" bash "$DISARM"
if [ -e "$REPO/.claude/settings.local.json" ]; then flunk "disarm left a settings file that handover made" "$(cat "$REPO/.claude/settings.local.json")"; else pass "disarm removed the settings file that handover made"; fi

# 3. From a linked worktree, the rules go to the main checkout.
mini_repo wt
run_in "$REPO" bash "$HANDOVER" --branch gated/mini --commit --session plan-session
git -C "$REPO" worktree add -q "$T/wt-linked" -b gated/linked plan-base || abort "cannot add a worktree"
run_in "$T/wt-linked" bash "$DISARM"
expect_rc "disarm from a linked worktree: exit code 0" 0
if [ -e "$REPO/.git/gated-run/armed" ] || [ -e "$REPO/.claude/settings.local.json" ]; then flunk "disarm from a worktree left state in the main checkout"; else pass "disarm from a worktree cleans the main checkout"; fi
