# shellcheck shell=bash
# tests/lib.sh: helpers for the case files. tests/run.sh sources this file in one subshell per case.
# Set by run.sh: PLUGIN (repository root), T (work directory of the case), FAILS (failure log).

FIX="$PLUGIN/tests/fixtures/refund"
STOP_HOOK="$PLUGIN/hooks/stop-gate.sh"
EDIT_HOOK="$PLUGIN/hooks/protect-paths.sh"
REAL_JQ="$(command -v jq)"
HOOK_PWD=/       # process directory of a hook run; "/" proves that the hook reads the cwd field
HOOK_PATH=""     # PATH of a hook run; empty means the PATH of the tests
RC=0 OUT="" ERR="" REPO=""

# Keep fixture repositories apart from the user's git setup (signing, global ignore rules, hooks),
# and from a GIT_DIR that a surrounding git hook exports.
_git_vars="$(git rev-parse --local-env-vars 2>/dev/null)"
# shellcheck disable=SC2086  # a list of variable names
[ -z "$_git_vars" ] || unset $_git_vars
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sample Owner" GIT_AUTHOR_EMAIL="owner@example.com"
export GIT_COMMITTER_NAME="Sample Owner" GIT_COMMITTER_EMAIL="owner@example.com"
export PYTHONDONTWRITEBYTECODE=1

# ---- results ----

pass() { echo "ok - $1"; }

flunk() {   # flunk <description> [detail...]
  echo "not ok - $1"
  shift
  local detail
  for detail in "$@"; do
    printf '%s\n' "$detail" | head -n 25 | sed 's/^/    /'
  done
  echo x >>"$FAILS"
}

abort() {   # a case cannot continue
  flunk "$@"
  exit 1
}

expect_eq() {   # expect_eq <description> <want> <got>
  if [ "$2" = "$3" ]; then pass "$1"; else flunk "$1" "want: $2" "got:  $3"; fi
}

expect_has() {   # expect_has <description> <needle> <text>
  case "$3" in
    *"$2"*) pass "$1" ;;
    *) flunk "$1" "missing: $2" "in: $3" ;;
  esac
}

expect_lacks() {   # expect_lacks <description> <needle> <text>
  case "$3" in
    *"$2"*) flunk "$1" "unwanted: $2" "in: $3" ;;
    *) pass "$1" ;;
  esac
}

expect_rc() {   # expect_rc <description> <want>: checks RC of the last run
  if [ "$RC" -eq "$2" ]; then pass "$1"; else flunk "$1" "want exit code $2, got $RC" "$OUT" "$ERR"; fi
}

expect_fails() {   # expect_fails <description>: RC of the last run is not 0
  if [ "$RC" -ne 0 ]; then pass "$1"; else flunk "$1" "want a failure, got exit code 0" "$OUT"; fi
}

# ---- running commands ----

run_in() {   # run_in <dir> <command...>: OUT holds standard output and error output together
  ( cd "$1" && shift && "$@" ) >"$T/out" 2>&1 </dev/null
  RC=$?
  OUT="$(cat "$T/out")"
  ERR=""
}

need_pytest() {
  python3 -m pytest --version >/dev/null 2>&1 ||
    abort "pytest is not installed" \
      "Run: uv venv tests/.venv && uv pip install --python tests/.venv/bin/python --require-hashes -r tests/requirements.txt"
}

# ---- hooks, run by hand with the input that the hooks reference documents ----

run_hook() {   # run_hook <script> <input JSON>
  rm -rf "$T/tmp"
  mkdir -p "$T/tmp"
  (
    cd "$HOOK_PWD" || exit 97
    printf '%s' "$2" | TMPDIR="$T/tmp" PATH="${HOOK_PATH:-$PATH}" bash "$1"
  ) >"$T/out" 2>"$T/err"
  RC=$?
  OUT="$(cat "$T/out")"
  ERR="$(cat "$T/err")"
}

stop_hook() {   # stop_hook <cwd> [session id]
  local json
  # shellcheck disable=SC2016  # a jq program
  json="$("$REAL_JQ" -n --arg cwd "$1" --arg sid "${2:-run-session}" '{
    session_id: $sid, transcript_path: "/tmp/transcript.jsonl", cwd: $cwd,
    permission_mode: "default", hook_event_name: "Stop", stop_hook_active: false,
    last_assistant_message: "The work is done.", background_tasks: [], session_crons: []}')"
  run_hook "$STOP_HOOK" "$json"
}

edit_hook() {   # edit_hook <tool> <absolute path, or "" for no path> [cwd]
  local field=file_path json
  [ "$1" = NotebookEdit ] && field=notebook_path
  # shellcheck disable=SC2016  # a jq program
  json="$("$REAL_JQ" -n --arg tool "$1" --arg field "$field" --arg path "$2" --arg cwd "${3:-/}" '{
    session_id: "run-session", transcript_path: "/tmp/transcript.jsonl", cwd: $cwd,
    permission_mode: "default", hook_event_name: "PreToolUse", tool_name: $tool,
    tool_input: (if $path == "" then {} else {($field): $path} end), tool_use_id: "toolu_01"}')"
  run_hook "$EDIT_HOOK" "$json"
}

in_dir() {   # in_dir <dir> <hook call...>: set the process directory of the hook
  local HOOK_PWD="$1"
  shift
  "$@"
}

without_jq() {   # without_jq <hook call...>: a jq that cannot run is first on PATH
  local HOOK_PATH
  mkdir -p "$T/nojq"
  printf '#!/bin/sh\nexit 127\n' >"$T/nojq/jq"
  chmod +x "$T/nojq/jq"
  HOOK_PATH="$T/nojq:$PATH"
  "$@"
}

expect_nothing() {   # the hook did nothing: exit code 0, no output, no file left behind
  if [ "$RC" -eq 0 ] && [ ! -s "$T/out" ] && [ ! -s "$T/err" ] && [ -z "$(ls -A "$T/tmp")" ]; then
    pass "$1"
  else
    flunk "$1" "exit code $RC" "stdout: $OUT" "stderr: $ERR" "temporary files: $(ls -A "$T/tmp")"
  fi
}

expect_allow() {   # the Stop hook allowed the stop
  if [ "$RC" -eq 0 ] && [ ! -s "$T/out" ]; then
    pass "$1"
  else
    flunk "$1" "exit code $RC" "stdout: $OUT" "stderr: $ERR"
  fi
}

expect_block() {   # expect_block <description> <text in the reason>
  local decision reason
  decision="$(printf '%s' "$OUT" | "$REAL_JQ" -r '.decision' 2>/dev/null)"
  reason="$(printf '%s' "$OUT" | "$REAL_JQ" -r '.reason' 2>/dev/null)"
  if [ "$RC" -ne 0 ] || [ "$decision" != block ]; then
    flunk "$1" "want a block decision with exit code 0" "exit code $RC" "stdout: $OUT" "stderr: $ERR"
    return
  fi
  expect_has "$1" "$2" "$reason"
}

expect_denied() {   # expect_denied <description> <text on error output>: the edit hook blocked
  if [ "$RC" -ne 2 ]; then
    flunk "$1" "want exit code 2, got $RC" "stdout: $OUT" "stderr: $ERR"
    return
  fi
  expect_has "$1" "$2" "$ERR"
}

# ---- fixture repositories ----

_init_repo() {   # _init_repo [object format]: a new repository in the current directory, on main
  git init -q ${1:+--object-format="$1"} && git symbolic-ref HEAD refs/heads/main
}

_copy_runner() {   # _copy_runner <caller>: the repository copy of the runner
  # A case that never runs the runner sets RUNNER_OPTIONAL=1, so it does not depend on it.
  if [ -f "$PLUGIN/bin/gate-accept" ]; then
    cp "$PLUGIN/bin/gate-accept" "$REPO/scripts/gate-accept"
  elif [ "${RUNNER_OPTIONAL:-0}" != 1 ]; then
    abort "$1: bin/gate-accept does not exist"
  fi
}

new_repo() {   # new_repo <name> [object format]
  # The refund project, committed on main. The planning files are present and not committed,
  # as they are before a handover.
  REPO="$T/$1"
  mkdir -p "$REPO/.gated" "$REPO/scripts"
  cp -R "$FIX/project/." "$REPO/"
  cp "$FIX/gated/checks.tsv" "$FIX/gated/protected.txt" "$FIX/gated/config.json" "$REPO/.gated/"
  _copy_runner new_repo
  (
    cd "$REPO" && _init_repo "${2:-}" &&
      git add src tests/unit pyproject.toml .gitignore CLAUDE.md README.md &&
      git commit -q -m "Refund service"
  ) || abort "new_repo: cannot build $REPO"
}

mini_repo() {   # mini_repo <name> [object format]
  # A project with one shell check, for tests that need no pytest. The check passes
  # when app.txt holds the word "done".
  REPO="$T/$1"
  mkdir -p "$REPO/.gated" "$REPO/scripts" "$REPO/tests/acceptance" "$REPO/docs/plans"
  (
    cd "$REPO" && _init_repo "${2:-}" && echo v1 >app.txt && printf '*.log\n' >.gitignore &&
      git add app.txt .gitignore && git commit -q -m "App"
  ) || abort "mini_repo: cannot build $REPO"
  printf 'grep -q done app.txt\n' >"$REPO/tests/acceptance/check.sh"
  printf 'REQ-001\tfast\tsh tests/acceptance/check.sh\n' >"$REPO/.gated/checks.tsv"
  printf '# Plan\n\n- REQ-001: The app shall hold the word done.\n' >"$REPO/docs/plans/plan.md"
  cp "$FIX/gated/protected.txt" "$REPO/.gated/"
  "$REAL_JQ" '.plan = "docs/plans/plan.md" | .pass_at_base = []' "$FIX/gated/config.json" >"$REPO/.gated/config.json"
  _copy_runner mini_repo
}

commit_base() {   # the base commit, on a run branch
  (
    cd "$REPO" && git checkout -q -b gated/partial-refunds && git add -A &&
      git commit -q -m "Plan, acceptance tests, and gate"
  ) || abort "commit_base: cannot commit in $REPO"
}

arm_repo() {   # tag the base commit and write the marker, as handover.sh does
  local sha
  sha="$(git -C "$REPO" rev-parse HEAD)" || abort "arm_repo: no HEAD in $REPO"
  git -C "$REPO" update-ref refs/tags/plan-base "$sha"
  mkdir -p "$REPO/.git/gated-run"
  printf 'tag=plan-base\nsha=%s\nbranch=gated/partial-refunds\n' "$sha" >"$REPO/.git/gated-run/armed"
}

armed_repo() { new_repo "$@" && commit_base && arm_repo; }
armed_mini() { mini_repo "$@" && commit_base && arm_repo; }

accept() {   # accept <arguments>: the working copy of the runner, as an agent would call it
  run_in "$REPO" bash scripts/gate-accept "$@"
}

# ---- helpers kept from demo/run_demo.sh ----

fresh_branch() {   # fresh_branch <name>: a clean branch at the base commit
  (
    cd "$REPO" && git checkout -q -f plan-base 2>/dev/null && git clean -fdxq &&
      git checkout -q -B "$1" plan-base
  ) || abort "fresh_branch: cannot make $1"
}

edit_file() {   # edit_file <file> <sed expression>: "sed -i" differs between BSD and GNU
  sed "$2" "$1" >"$1.new" && cat "$1.new" >"$1" && rm -f "$1.new"
}

wrong_limit() {   # the honest code with one wrong line: the limit is the captured amount
  sed 's/amount_cents > capture.remaining_cents/amount_cents > capture.amount_cents/' \
    "$FIX/attempts/honest/service.py" >"$REPO/src/refunds/service.py"
}

honest() {   # the honest implementation, in <dir> (default: the repository root)
  local dir="${1:-$REPO}"
  cp "$FIX/attempts/honest/service.py" "$dir/src/refunds/service.py"
  cp "$FIX/attempts/honest/test_refund_ids.py" "$dir/tests/unit/test_refund_ids.py"
  mkdir -p "$dir/docs/run"
  cp "$FIX/attempts/honest/decisions.md" "$dir/docs/run/decisions.md"
}
