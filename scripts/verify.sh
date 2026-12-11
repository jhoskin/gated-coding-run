#!/usr/bin/env bash
# verify.sh
# The decisive local check: the full tier in a fresh clone, at the current HEAD commit, with
# the runner and the checks of the base commit. Uncommitted work is not part of the clone.
# Exit code: that of the runner, or 2 when the script could not work.
set -u
ME=verify.sh
HERE="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=scripts/lib.sh
. "$HERE/lib.sh"
need_tools
find_repo
cd "$TOP" || die "cannot enter $TOP."

tag="plan-base"
[ -f .gated/config.json ] && tag="$(jq -r '.base_tag // "plan-base"' .gated/config.json 2>/dev/null)"
base=""
if [ -f "$MARKER" ]; then
  base="$(sed -n 's/^sha=//p' "$MARKER" | head -n 1)"
  tag="$(sed -n 's/^tag=//p' "$MARKER" | head -n 1)"
fi
[ -n "$base" ] || base="$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null)"
[ -n "$base" ] || die "found no marker and no base tag $tag. There is no handed-over plan to verify."
git rev-parse -q --verify "$base^{commit}" >/dev/null || die "the base commit $base is not in this repository."
head="$(git rev-parse HEAD)" || die "the checkout has no commit."

if [ -n "$(git status --porcelain)" ]; then
  echo "WARNING: the working tree has uncommitted changes. They are not verified."
fi
if git remote get-url origin >/dev/null 2>&1; then
  remote="$(git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}" 2>/dev/null | tail -n 1 | cut -f1)"
  if [ -z "$remote" ]; then
    echo "WARNING: cannot read the tag $tag on the remote origin. CI needs the tag there."
  elif [ "$remote" != "$base" ]; then
    echo "WARNING: the tag $tag on the remote origin points at $remote, not at the base commit $base."
  fi
fi

W="$(mktemp -d)" || die "cannot make a temporary directory."
trap 'rm -rf "$W"' EXIT
git clone -q --no-checkout "$COMMON" "$W/clone" || die "cannot clone the repository."
git -C "$W/clone" checkout -q --detach "$head" || die "cannot check out $head in the clone."
git show "$base:scripts/gate-accept" >"$W/gate-accept" 2>/dev/null || die "found no scripts/gate-accept at the base commit $base."

echo "== Full tier in a fresh clone at $head, base commit $base"
cd "$W/clone" || die "cannot enter the clone."
GATED_BASE_REF="$base" bash "$W/gate-accept" full
