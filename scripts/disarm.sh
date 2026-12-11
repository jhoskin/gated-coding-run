#!/usr/bin/env bash
# disarm.sh
# Switch off the gate of this repository: remove the marker, and remove exactly the deny
# rules that the handover added to the local settings file. The base tag stays, because CI
# needs it until the merge. The script prints the commands that delete it.
set -u
ME=disarm.sh
HERE="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck source=scripts/lib.sh
. "$HERE/lib.sh"
need_tools
find_repo

settings="$MAIN/.claude/settings.local.json"
tag=""
[ -f "$MARKER" ] && tag="$(sed -n 's/^tag=//p' "$MARKER" | head -n 1)"
if [ ! -e "$MARKER" ] && [ ! -e "$RECORD" ]; then
  echo "The repository is not armed. Nothing changed."
  exit 0
fi

if [ -s "$RECORD" ] && [ -f "$settings" ]; then
  result="$(jq -s --slurpfile rec "$RECORD" '
    .[0] as $d | $rec[0] as $r
    | (($d.permissions.deny // []) - ($r.rules // [])) as $left
    | ($d | if (.permissions | type) == "object" and (.permissions | has("deny")) then .permissions.deny = $left else . end
          | if $r.made_deny and .permissions.deny == [] then del(.permissions.deny) else . end
          | if $r.made_permissions and .permissions == {} then del(.permissions) else . end) as $out
    | { remove_file: ($r.made_file and $out == {}), doc: $out }' "$settings")" ||
    die "cannot read $settings. Remove the deny rules by hand, then run disarm again."
  if [ "$(printf '%s\n' "$result" | jq -r .remove_file)" = true ]; then
    rm -f "$settings"
    rmdir "$MAIN/.claude" 2>/dev/null   # only when the handover made it and it is empty
  else
    printf '%s\n' "$result" | jq .doc >"$settings"
  fi
  echo "Removed the deny rules of the gate from $settings."
fi
rm -f "$RECORD" "$MARKER"
rmdir "$COMMON/gated-run" 2>/dev/null

echo "The repository is disarmed. The hooks do nothing now."
if [ -n "$tag" ] && git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  echo "The base tag $tag is still there. CI needs it until the merge. After the merge, delete it:"
  echo "  git tag -d $tag"
  echo "  git push origin :refs/tags/$tag"
fi
