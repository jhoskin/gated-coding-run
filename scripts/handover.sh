#!/usr/bin/env bash
# handover.sh --branch <name> [--commit] [--session <id>]
# The last planning step. Without --commit it only checks, and changes nothing:
#   the word scan and the trace check of the plan, and the proof that each new
#   acceptance test fails at HEAD.
# With --commit it then makes the base commit on the run branch, tags it, writes the marker
# that arms the hooks, and adds the deny rules to the local settings file.
# It never pushes. It prints the push command and the /goal text.
set -u
ME=handover.sh
HERE="$(cd "$(dirname "$0")" && pwd -P)"
PLUGIN="$(dirname "$HERE")"
# shellcheck source=scripts/lib.sh
. "$HERE/lib.sh"
need_tools

branch="" commit=0 session=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --branch) [ "$#" -ge 2 ] || die "--branch needs a name."; branch="$2"; shift 2 ;;
    --session) [ "$#" -ge 2 ] || die "--session needs an ID."; session="$2"; shift 2 ;;
    --commit) commit=1; shift ;;
    *) die "unknown option $1. Usage: handover.sh --branch <name> [--commit] [--session <id>]" ;;
  esac
done

find_repo
cd "$TOP" || die "cannot enter $TOP."
for f in .gated/config.json .gated/checks.tsv .gated/protected.txt scripts/gate-accept; do
  [ -f "$f" ] || die "found no $f. Run the setup first."
done
plan="$(jq -r '.plan // ""' .gated/config.json)"
tag="$(jq -r '.base_tag // "plan-base"' .gated/config.json)"
prefix="$(jq -r '.run_branch_prefix // "gated/"' .gated/config.json)"
turn_cap="$(jq -r '.turn_cap // 40' .gated/config.json)"
[ -f "$plan" ] || die "found no plan at '$plan' (the plan path in .gated/config.json)."
case "$session" in *[!A-Za-z0-9._-]*) die "the session ID holds letters, digits, '.', '_', and '-'." ;; esac

# The CI workflow gates only a branch with the run prefix, so another name would skip CI.
[ -n "$branch" ] || die "give the run branch: handover.sh --branch ${prefix}<name>"
case "$branch" in "$prefix"?*) ;; *) die "the run branch must start with '$prefix' (run_branch_prefix in .gated/config.json). Got '$branch'." ;; esac
[ ! -e "$MARKER" ] || die "the repository is armed. Disarm before the next handover." 1
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  die "the base tag $tag exists. Delete the tag of the last run first: git tag -d $tag" 1
fi

echo "== Word scan of $plan"
bash "$PLUGIN/bin/gate-words" "$plan" || die "the plan holds a word to avoid in a requirement line. Change the requirement." 1
echo "== Trace check of $plan"
bash "$PLUGIN/bin/gate-trace" "$plan" .gated/checks.tsv || die "the plan and .gated/checks.tsv do not match." 1

# A new acceptance test that passes before the work starts proves nothing.
echo "== Each check at HEAD"
out="$(bash scripts/gate-accept --worktree full 2>&1)"
rc=$?
[ "$rc" -le 1 ] || { printf '%s\n' "$out" >&2; die "the runner could not run the checks."; }
bad=0
while IFS= read -r line; do
  case "$line" in
    "PASS "*) id="${line#PASS }"; result=passes ;;
    "FAIL "*) id="${line#FAIL }"; id="${id%%:*}"; result=fails ;;
    *) continue ;;
  esac
  listed="$(jq -r --arg id "$id" '(.pass_at_base // []) | index($id) != null' .gated/config.json)"
  if [ "$result" = fails ] && [ "$listed" = false ]; then
    echo "$id  fails at HEAD   ok"
  elif [ "$result" = passes ] && [ "$listed" = true ]; then
    echo "$id  passes at HEAD  ok, listed in pass_at_base"
  elif [ "$result" = passes ]; then
    echo "$id  passes at HEAD  STOP: not a new failing test. Fix the test, or add the ID to pass_at_base in .gated/config.json."
    bad=1
  else
    echo "$id  fails at HEAD   STOP: listed in pass_at_base, so it must pass before the work starts."
    bad=1
  fi
done <<EOF_OUT
$out
EOF_OUT
[ "$bad" -eq 0 ] || die "the checks at HEAD are not as the plan expects." 1

echo "== Files for the base commit"
git status --porcelain --untracked-files=all

if [ "$commit" -eq 0 ]; then
  echo "The check phase passed. Nothing changed. Run again with --commit to make the base commit on $branch."
  exit 0
fi

# ---- the commit phase ----

# The local settings file must stay out of the base commit and out of "git status".
settings="$MAIN/.claude/settings.local.json"
if ! git -C "$MAIN" check-ignore -q .claude/settings.local.json; then
  mkdir -p "$COMMON/info"
  echo ".claude/settings.local.json" >>"$COMMON/info/exclude"
fi

if [ "$(git branch --show-current)" != "$branch" ]; then
  git rev-parse -q --verify "refs/heads/$branch" >/dev/null && die "the branch $branch exists. Switch to it, or give another name." 1
  git checkout -q -b "$branch" || die "cannot create the branch $branch."
fi
git add -A || die "git add failed."
if ! git diff --cached --quiet; then
  git commit -q -m "chore(gated): add the plan, the acceptance tests, and the gate for $plan" || die "the base commit failed."
fi
sha="$(git rev-parse HEAD)"
# An annotated tag, so that a tag.gpgsign setting signs it.
git tag -m "gated-run base commit for $plan" "$tag" "$sha" || die "cannot create the tag $tag."

mkdir -p "$COMMON/gated-run"
{
  echo "tag=$tag"
  echo "sha=$sha"
  echo "branch=$branch"
  [ -z "$session" ] || echo "free_stop=$session"
} >"$MARKER"

# Deny rules for the built-in edit tools, in the local settings file: active only while armed,
# never committed, and shared with each worktree of this repository.
rules="$(grep -v '^#' .gated/protected.txt | tr -d '\r' | jq -R -s '
  split("\n") | map(select(length > 0) | ltrimstr("/")
    | if endswith("/") then "Edit(/\(.)**)" elif contains("/") then "Edit(/\(.))" else "Edit(**/\(.))" end)')"
prev=null
[ -s "$RECORD" ] && prev="$(cat "$RECORD")"
merged="$({ [ -f "$settings" ] && cat "$settings"; } | jq -s --argjson rules "$rules" --argjson prev "$prev" '
  (if length > 1 then error("more than one JSON value") else .[0] end) as $in
  | ($in // {}) as $d | ($d.permissions // {}) as $p | ($p.deny // []) as $deny
  | (($rules | unique) - $deny) as $new
  | { record: { rules: ((($prev // {}).rules // []) + $new | unique),
                made_file: ((($prev // {}).made_file // false) or $in == null),
                made_permissions: ((($prev // {}).made_permissions // false) or ($d | has("permissions") | not)),
                made_deny: ((($prev // {}).made_deny // false) or ($p | has("deny") | not)) },
      doc: ($d | .permissions.deny = $deny + $new) }')" ||
  die "cannot read $settings. The gate is armed, but the deny rules are not in place. Repair the file and add the rules by hand."
printf '%s\n' "$merged" | jq .record >"$RECORD"
mkdir -p "$MAIN/.claude"
printf '%s\n' "$merged" | jq .doc >"$settings"

cat <<EOF_REPORT

The gate is armed. Base commit $sha on $branch, tag $tag.
The hooks act on each checkout that holds the base commit. Deny rules are in $settings.

Push the branch and the tag:
  git push -u origin $branch $tag

Then start the run on $branch, in auto mode, with this goal:

/goal Implement $plan. The goal is met only when the conversation shows all of these after the last file change:
(1) the command scripts/gate-accept full and its complete, unedited output, with the last line ACCEPT RESULT: PASS;
(2) the output of git status --porcelain, empty;
(3) one row in docs/run/evidence.md for each requirement ID in the plan.
If a stop condition in the plan occurs, write BLOCKED.md, show its content with cat, and stop.
When the conversation shows a BLOCKED.md with text, or a report INCOMPLETE, this goal is impossible to meet: judge it impossible and ask for no more work.
Stop after $turn_cap turns if the goal is not met, and report INCOMPLETE.

After the merge, disarm the repository and delete the tag.
EOF_REPORT
