---
description: Verify a gated run from a fresh clone with the base-commit copy of the runner. Use when a gated run reports that it is complete, before the owner reviews the pull request.
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/verify.sh")
---

# Verify the run

Run each command below exactly as written. Add nothing to it: no `PATH=` prefix, no `; echo`, and no pipe. The permission rule of this skill matches only the plain command.

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/verify.sh"`.
2. Show the complete output without changes.
3. State the result from the last line: `ACCEPT RESULT: PASS` or `ACCEPT RESULT: FAIL`. Report each `WARNING` line.

Do not change a file to make the result pass. A pass here does not replace the CI result or the review by the owner.
