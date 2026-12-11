# shellcheck shell=bash
# shellcheck disable=SC2034  # the scripts read the variables that find_repo sets
# scripts/lib.sh: shared by the owner-step scripts.

die() {   # die <message> [exit code]
  echo "$ME: $1" >&2
  exit "${2:-2}"
}

need_tools() {
  local tool
  for tool in git jq; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool is not installed. Install $tool and run the command again."
  done
}

find_repo() {   # sets TOP, COMMON, MARKER, RECORD, MAIN for the current directory
  local common
  TOP="$(git rev-parse --show-toplevel 2>/dev/null)" || die "the current directory is not in a git checkout."
  common="$(git rev-parse --git-common-dir)" || die "cannot find the git directory."
  COMMON="$(cd "$common" && pwd -P)" || die "cannot enter the git directory."
  MARKER="$COMMON/gated-run/armed"
  RECORD="$COMMON/gated-run/deny-rules.json"   # the deny rules that handover added
  # git lists the main checkout first. The local settings file of each worktree is the one there.
  MAIN="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
  [ -n "$MAIN" ] || MAIN="$TOP"
}

write_if_changed() {   # write_if_changed <new content file> <target>: leave an equal file alone
  local dir
  if [ -f "$2" ] && cmp -s "$1" "$2"; then return 0; fi
  dir="$(dirname "$2")"
  [ -d "$dir" ] || mkdir -p "$dir"
  cat "$1" >"$2"
  echo "wrote $2"
}
