#!/usr/bin/env bash
# setup.sh --plan <path> [--acceptance-dir <dir>] [--base-tag <name>] [--run-prefix <prefix>] [--turn-cap <n>]
# Opt a repository in to gated runs. Writes .gated/, scripts/gate-accept, and the CI workflow.
# A second run with the same arguments changes no file. Setup writes no deny rule and arms
# nothing: the handover does that, after the plan and the tests are final.
set -u
ME=setup.sh
HERE="$(cd "$(dirname "$0")" && pwd -P)"
PLUGIN="$(dirname "$HERE")"
# shellcheck source=scripts/lib.sh
. "$HERE/lib.sh"
need_tools

plan="" acceptance="tests/acceptance" base_tag="" prefix="" turn_cap=""
while [ "$#" -gt 0 ]; do
  [ "$#" -ge 2 ] || die "the option $1 needs a value."
  case "$1" in
    --plan) plan="$2" ;;
    --acceptance-dir) acceptance="${2%/}" ;;
    --base-tag) base_tag="$2" ;;
    --run-prefix) prefix="$2" ;;
    --turn-cap) turn_cap="$2" ;;
    *) die "unknown option $1. Usage: setup.sh --plan <path> [--acceptance-dir <dir>] [--base-tag <name>] [--run-prefix <prefix>] [--turn-cap <n>]" ;;
  esac
  shift 2
done

find_repo
[ ! -e "$MARKER" ] || die "the repository is armed. Setup would change protected files. Disarm first."
cd "$TOP" || die "cannot enter $TOP."
W="$(mktemp -d)" || die "cannot make a temporary directory."
trap 'rm -rf "$W"' EXIT

# Config: the defaults, then the values of an existing file, then the options of this call.
existing='{}'
if [ -f .gated/config.json ]; then
  existing="$(jq -c . .gated/config.json 2>/dev/null)" || die ".gated/config.json is not valid JSON."
fi
jq --argjson old "$existing" --arg plan "$plan" --arg tag "$base_tag" --arg prefix "$prefix" --arg cap "$turn_cap" '
  . * $old
  | if $plan != "" then .plan = $plan else . end
  | if $tag != "" then .base_tag = $tag else . end
  | if $prefix != "" then .run_branch_prefix = $prefix else . end
  | if $cap != "" then .turn_cap = ($cap | tonumber) else . end' "$PLUGIN/templates/config.json" >"$W/config.json" ||
  die "cannot build .gated/config.json. The turn cap must be a number."
plan="$(jq -r '.plan // ""' "$W/config.json")"
[ -n "$plan" ] || die "give the plan path: setup.sh --plan docs/plans/<name>.md"
base_tag="$(jq -r .base_tag "$W/config.json")"
prefix="$(jq -r .run_branch_prefix "$W/config.json")"
# The hook timeout in hooks.json is 900 seconds. The watchdog must fire before it.
jq -e '(.stop_timeout_seconds | type) == "number" and .stop_timeout_seconds >= 1 and .stop_timeout_seconds <= 840' "$W/config.json" >/dev/null ||
  die "stop_timeout_seconds in .gated/config.json must be from 1 to 840."
case "$base_tag$prefix" in *[!A-Za-z0-9._/-]*) die "the base tag and the run prefix hold letters, digits, '.', '_', '/', and '-'." ;; esac
write_if_changed "$W/config.json" .gated/config.json

# The owner edits these three files, so setup creates them and never replaces them.
if [ ! -f .gated/checks.tsv ]; then
  printf '# One check for each line: ID, tab, tier (fast or full), tab, command.\n# Example: REQ-001<tab>fast<tab>python3 -m pytest -q tests/acceptance -k req_001\n' >"$W/checks.tsv"
  write_if_changed "$W/checks.tsv" .gated/checks.tsv
fi
if [ ! -f .gated/protected.txt ]; then
  plan_dir="$(dirname "$plan")"
  sed -e "s|__PLAN_DIR__|$plan_dir|" -e "s|__ACCEPTANCE_DIR__|$acceptance|" "$PLUGIN/templates/protected.txt" >"$W/protected.txt"
  write_if_changed "$W/protected.txt" .gated/protected.txt
fi
if [ ! -f .github/workflows/gated-accept.yml ]; then
  sed -e "s|__BASE_TAG__|$base_tag|" -e "s|__RUN_PREFIX__|$prefix|" "$PLUGIN/templates/gated-accept.yml" >"$W/gated-accept.yml"
  write_if_changed "$W/gated-accept.yml" .github/workflows/gated-accept.yml
else
  grep -q "BASE_TAG: $base_tag\$" .github/workflows/gated-accept.yml ||
    echo "note: .github/workflows/gated-accept.yml exists and does not name the base tag $base_tag. Setup did not change it."
fi

# CI does not load plugins, so the repository holds its own copy of the runner.
write_if_changed "$PLUGIN/bin/gate-accept" scripts/gate-accept
[ -x scripts/gate-accept ] || chmod +x scripts/gate-accept

echo "Setup is complete. Plan: $plan. Base tag: $base_tag. Run branch prefix: $prefix."
echo "Next: add each check to .gated/checks.tsv, and the test configuration files to .gated/protected.txt."
