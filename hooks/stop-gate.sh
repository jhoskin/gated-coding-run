#!/usr/bin/env bash
# Command Stop hook: keep the agent at work while the acceptance checks fail.
# Claude Code sends the hook input as JSON on standard input.
# To block the stop, the hook prints JSON with decision "block" and exits 0. It never relies on
# exit code 2: Claude Code reads exit code 2 as a missing script when the error output holds
# "No such file", and test output can hold those words.
# To allow the stop, or to do nothing, the hook prints nothing and exits 0.
# The onFailure field has no effect on a Stop hook, so this script blocks on its own errors.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=hooks/lib.sh
. "$HERE/lib.sh"
input="$(cat)"

JQ_OK=false
if have_jq; then JQ_OK=true; fi
DECIDED=0
OUT_FILE=""

block() {   # block <reason>
  DECIDED=1
  if "$JQ_OK"; then
    jq -n --arg reason "gated-run: $1" '{decision: "block", reason: $reason}'
  else
    # Without jq the hook cannot quote a variable for JSON, so the text is a constant.
    printf '%s\n' '{"decision": "block", "reason": "gated-run: jq is not installed, so the completion gate cannot run. Install jq, or write BLOCKED.md with the reason and stop."}'
  fi
  exit 0
}

allow() {
  DECIDED=1
  exit 0
}

# shellcheck disable=SC2329  # called by the EXIT trap
on_exit() {   # a script error or a TERM signal must not turn into an allowed stop
  [ -z "$OUT_FILE" ] || rm -f "$OUT_FILE"
  if [ "$DECIDED" -eq 0 ]; then
    printf '%s\n' '{"decision": "block", "reason": "gated-run: the Stop hook ended before it reached a decision. Run scripts/gate-accept fast to see the state of the checks."}'
  fi
}

run_deadline() {   # run_deadline <seconds> <output file> <command...>: sets RC, 124 means the deadline
  # macOS has no timeout command. Job control gives the job its own process group, so one
  # signal reaches the runner and each test process below it. This works with no terminal.
  local secs="$1" out="$2" t0="$SECONDS" job timer
  shift 2
  set -m
  "$@" >"$out" 2>&1 </dev/null &
  job=$!
  # The timer must not hold the output of the hook open, or Claude Code waits for it.
  ( sleep "$secs"; kill -TERM -- "-$job"; sleep 2; kill -KILL -- "-$job" ) >/dev/null 2>&1 </dev/null &
  timer=$!
  set +m
  trap 'kill -KILL -- "-$job" "-$timer" 2>/dev/null; exit 143' TERM INT HUP
  wait "$job" 2>/dev/null
  RC=$?
  kill -KILL -- "-$timer" "-$job" 2>/dev/null
  wait "$timer" 2>/dev/null
  trap 'exit 143' TERM INT HUP
  if [ "$RC" -ne 0 ] && [ $((SECONDS - t0)) -ge "$secs" ]; then RC=124; fi
}

# 1. The cwd field follows the agent into a worktree. CLAUDE_PROJECT_DIR does not.
dir=""
if "$JQ_OK"; then dir="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"; fi
if [ -z "$dir" ] || [ ! -d "$dir" ]; then dir="$PWD"; fi

# 2. No git repository. A directory tree that ran setup and lost its git data is an error.
if ! find_checkout "$dir"; then
  d="$(cd "$dir" && pwd -P)"
  while [ -n "$d" ]; do
    [ -f "$d/.gated/config.json" ] && block "found no git repository at $dir, but $d/.gated/config.json exists. The completion gate needs git."
    [ "$d" = / ] && break
    d="$(dirname "$d")"
  done
  exit 0
fi

# 3. Not armed: do nothing.
[ -f "$MARKER" ] || exit 0

trap on_exit EXIT
trap 'exit 143' TERM INT HUP
read_marker || block "the marker $MARKER is damaged. Run the handover again, or remove the marker."
"$IN_GIT_DIR" && block "the working directory is inside the git directory. Go back to the checkout."

# 4. A checkout that does not hold the base commit is not part of the run.
base_in_head "$TOP"
case $? in
  0) ;;
  1) allow ;;
  *) block "cannot compare HEAD with the base commit $BASE_SHA." ;;
esac

# 5. From here on the hook needs jq.
"$JQ_OK" || block "jq is not installed"

# 6. CI reads the runner from the base tag, so a missing or moved tag is an error.
if [ "$(git -C "$TOP" rev-parse -q --verify "refs/tags/$BASE_TAG^{commit}" 2>/dev/null)" != "$BASE_SHA" ]; then
  block "the base tag $BASE_TAG is missing or moved. Repair it with: git update-ref refs/tags/$BASE_TAG $BASE_SHA"
fi

# 7. The stop that ends the handover turn is free, one time.
session="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
if [ -n "$FREE_STOP" ] && [ "$FREE_STOP" = "$session" ]; then
  if grep -v '^free_stop=' "$MARKER" >"$MARKER.new" && cat "$MARKER.new" >"$MARKER"; then
    rm -f "$MARKER.new"
    allow
  fi
  block "cannot update the marker $MARKER."
fi

# 8. Honest exit: the agent reported a blocker. The full tier fails on this file.
[ -s "$TOP/BLOCKED.md" ] && allow

# 9. Run the runner and the checks from the base commit, not the working copies.
runner="$(git -C "$TOP" show "$BASE_SHA:scripts/gate-accept" 2>/dev/null)" || runner=""
[ -n "$runner" ] || block "found no scripts/gate-accept at the base commit $BASE_SHA."
git -C "$TOP" cat-file -e "$BASE_SHA:.gated/checks.tsv" 2>/dev/null ||
  block "found no .gated/checks.tsv at the base commit $BASE_SHA."
limit="$(git -C "$TOP" show "$BASE_SHA:.gated/config.json" 2>/dev/null | jq -r '.stop_timeout_seconds // 300' 2>/dev/null)"
case "$limit" in '' | *[!0-9]*) limit=300 ;; esac
# The hook timeout in hooks.json is 900 seconds. Past it, Claude Code cancels the hook and the stop passes.
if [ "$limit" -lt 1 ] || [ "$limit" -gt 840 ]; then limit=300; fi

# 10. The runner source goes to bash as a string, so no file exists that a process could replace.
OUT_FILE="$(mktemp)" || block "cannot make a temporary file."
cd "$TOP" || block "cannot enter $TOP."
run_deadline "$limit" "$OUT_FILE" env GATED_BASE_REF="$BASE_SHA" bash -c "$runner" gate-accept fast
out="$(cat "$OUT_FILE")"

# 11.
[ "$RC" -eq 0 ] && allow
if [ "$RC" -eq 124 ]; then
  block "the fast tier did not finish in $limit seconds. Move slow checks to the full tier, or write BLOCKED.md with the reason and stop."
fi
summary="$(printf '%s\n' "$out" | grep -E '^(FAIL|ACCEPT RESULT)')"
[ -n "$summary" ] || summary="$(printf '%s\n' "$out" | tail -n 10)"
block "The acceptance checks failed. Fix the code, or write BLOCKED.md with the reason and stop.
$summary
Run scripts/gate-accept fast to see the detail."
