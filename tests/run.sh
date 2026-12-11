#!/usr/bin/env bash
# tests/run.sh [name...]
# Runs the named test cases from tests/cases/, or each case when no name is given.
# Exit code 0 means that every assertion passed. A case that cannot run counts as failed.
# Needs: bash, git 2.32 or later, jq, python3 with pytest (see tests/requirements.txt).
set -u
HERE="$(cd "$(dirname "$0")" && pwd -P)"
PLUGIN="$(dirname "$HERE")"
ALL="validate hooks-inert shortcuts worktree hook-errors blocked trace setup-twice protect guards words handover disarm verify"

for tool in bash git jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "tests/run.sh: $tool is not installed" >&2; exit 2; }
done
# The fixture checks call "python3 -m pytest". A local venv supplies it when it exists.
if [ -d "$HERE/.venv/bin" ]; then PATH="$HERE/.venv/bin:$PATH"; fi
export PATH PLUGIN

if [ "$#" -eq 0 ]; then
  # shellcheck disable=SC2086  # the list is split on purpose
  set -- $ALL
fi
for name in "$@"; do
  [ -f "$HERE/cases/$name.sh" ] || { echo "tests/run.sh: unknown test: $name" >&2; exit 2; }
done

ROOT="$(cd "$(mktemp -d)" && pwd -P)"   # physical path: git prints physical paths
trap 'rm -rf "$ROOT"' EXIT
failed=""
for name in "$@"; do
  echo "# $name"
  FAILS="$ROOT/$name.fails"
  : >"$FAILS"
  (
    T="$ROOT/$name"
    mkdir -p "$T"
    export FAILS T
    # shellcheck source=tests/lib.sh
    . "$HERE/lib.sh"
    # shellcheck disable=SC1090  # the case file is chosen at run time
    . "$HERE/cases/$name.sh"
  )
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "not ok - $name: the case file ended with exit code $rc"
    echo x >>"$FAILS"
  fi
  if [ -s "$FAILS" ]; then failed="$failed $name"; fi
done

if [ -n "$failed" ]; then
  echo "TEST RESULT: FAIL ($failed )"
  exit 1
fi
echo "TEST RESULT: PASS"
