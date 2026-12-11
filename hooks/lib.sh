# shellcheck shell=bash
# shellcheck disable=SC2034  # the two hooks read the variables that these functions set
# hooks/lib.sh: shared by stop-gate.sh and protect-paths.sh.
# Both hooks must do nothing outside a gated checkout, because a plugin hook fires in
# every session that loads the plugin. These functions find out where the hook is.

have_jq() {   # a probe, not a lookup: a jq that is on PATH and cannot run also counts as missing
  jq -n 1 >/dev/null 2>&1
}

find_checkout() {   # find_checkout <dir>
  # Sets COMMON (the git directory that each worktree shares), MARKER, TOP (the root of the
  # checkout), and IN_GIT_DIR. Returns 1 when <dir> is not in a git repository.
  local dir="$1" common
  TOP="" COMMON="" MARKER="" IN_GIT_DIR=false
  common="$(git -C "$dir" rev-parse --git-common-dir 2>/dev/null)" || return 1
  # git prints a path relative to <dir>. --path-format=absolute needs git 2.31.
  COMMON="$(cd "$dir" 2>/dev/null && cd "$common" 2>/dev/null && pwd -P)" || return 1
  MARKER="$COMMON/gated-run/armed"
  if [ "$(git -C "$dir" rev-parse --is-inside-git-dir 2>/dev/null)" = true ]; then
    IN_GIT_DIR=true   # no checkout root here, and the marker lives in this directory
    return 0
  fi
  TOP="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || return 1
  [ -n "$TOP" ]
}

read_marker() {   # sets BASE_TAG, BASE_SHA, FREE_STOP from the marker that handover.sh wrote
  BASE_TAG="$(sed -n 's/^tag=//p' "$MARKER" 2>/dev/null | head -n 1)"
  BASE_SHA="$(sed -n 's/^sha=//p' "$MARKER" 2>/dev/null | head -n 1)"
  FREE_STOP="$(sed -n 's/^free_stop=//p' "$MARKER" 2>/dev/null | head -n 1)"
  # The values go into git commands and into a repair command for the agent.
  case "$BASE_TAG" in '' | -* | *[!A-Za-z0-9._/-]*) return 1 ;; esac
  case "$BASE_SHA" in '' | *[!0-9a-f]*) return 1 ;; esac
}

base_in_head() {   # base_in_head <checkout root>
  # 0: the base commit is an ancestor of HEAD, so the checkout is gated.
  # 1: it is not, so the hooks do nothing here.
  # 2: git cannot tell (a missing commit, an unborn HEAD). The caller must not read this as 1,
  #    or each git error would switch off the gate.
  git -C "$1" rev-parse -q --verify "$BASE_SHA^{commit}" >/dev/null 2>&1 || return 2
  git -C "$1" merge-base --is-ancestor "$BASE_SHA" HEAD 2>/dev/null
  case $? in
    0) return 0 ;;
    1) return 1 ;;
    *) return 2 ;;
  esac
}
