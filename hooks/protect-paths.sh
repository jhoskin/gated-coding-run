#!/usr/bin/env bash
# PreToolUse hook for Edit, Write, and NotebookEdit: block a change to a protected path.
# Exit code 2 blocks the tool call, and Claude Code returns the error output to the agent.
# hooks.json registers this hook with onFailure "block", so a crash also blocks the edit.
# The hook does nothing outside a gated checkout.
set -u
HERE="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=hooks/lib.sh
. "$HERE/lib.sh"
input="$(cat)"

deny() {   # deny <reason>
  {
    echo "Blocked by gated-run: $1"
    echo "If the plan cannot be met without this change, write BLOCKED.md with the reason and stop."
  } >&2
  exit 2
}

JQ_OK=false
if have_jq; then JQ_OK=true; fi
file="" cwd=""
if "$JQ_OK"; then
  file="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' 2>/dev/null)"
  cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
fi
if [ -z "$cwd" ] || [ ! -d "$cwd" ]; then cwd="$PWD"; fi
file="${file//\\//}"   # Windows separators

# The target file names the repository, not cwd: an agent can run cd before an edit.
# The file may not exist yet, so start from the nearest directory that does.
rest=""
if [ -n "$file" ]; then
  case "$file" in /*) ;; *) file="$cwd/$file" ;; esac
  anc="$(dirname "$file")"
  rest="$(basename "$file")"
  while [ ! -d "$anc" ]; do
    rest="$(basename "$anc")/$rest"
    anc="$(dirname "$anc")"
  done
else
  anc="$cwd"
fi

find_checkout "$anc" || exit 0
[ -f "$MARKER" ] || exit 0
read_marker || deny "the marker $MARKER is damaged."
# The marker is in the git directory. An edit there could switch off the gate.
"$IN_GIT_DIR" && deny "$file is inside the git directory of an armed repository."

base_in_head "$TOP"
case $? in
  0) ;;
  1) exit 0 ;;
  *) deny "cannot compare HEAD with the base commit $BASE_SHA." ;;
esac

# In a gated checkout the hook blocks each edit that it cannot judge.
"$JQ_OK" || deny "jq is not installed, so the hook cannot read the edit."
[ -n "$file" ] || deny "the hook input has no file path."
git -C "$TOP" cat-file -e "$BASE_SHA:.gated/protected.txt" 2>/dev/null ||
  deny "found no .gated/protected.txt at the base commit $BASE_SHA."
runner="$(git -C "$TOP" show "$BASE_SHA:scripts/gate-accept" 2>/dev/null)" || runner=""
[ -n "$runner" ] || deny "found no scripts/gate-accept at the base commit $BASE_SHA."

# The base-commit copy of the runner holds the matcher, so this hook and the guard checks
# cannot disagree after a plugin update. git resolves ".." and symlinks in the prefix.
rel="$(git -C "$anc" rev-parse --show-prefix 2>/dev/null)$rest"
hit="$(cd "$TOP" && GATED_BASE_REF="$BASE_SHA" bash -c "$runner" gate-accept match "$rel" 2>&1)"
case $? in
  0) deny "$rel is a protected path (pattern $hit)." ;;
  1) exit 0 ;;
  *) deny "the runner cannot check $rel: $hit" ;;
esac
