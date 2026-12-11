---
description: Hand a finished plan over to a gated run. Proves that the new tests fail, makes the base commit and tag, and arms the gate.
argument-hint: "[run branch]"
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/handover.sh" *)
---

# Hand over to the run

Run each command below exactly as written. Add nothing to it: no `PATH=` prefix, no `; echo`, and no pipe. The permission rule of this skill matches only the plain command.

Hand the plan over. Run branch from the owner: `$ARGUMENTS`

1. The run branch must start with `run_branch_prefix` from `.gated/config.json`. If the owner gave none, propose `<prefix><plan file name>` and ask.
2. Run the check phase: `"${CLAUDE_PLUGIN_ROOT}/scripts/handover.sh" --branch <branch>`. It changes nothing.
3. If a line says `STOP`, show it. For a check that passes at HEAD, ask the owner: is it a check of existing behavior? Only on a yes, add its ID to `pass_at_base` in `.gated/config.json`. Then run the check phase again.
4. Show the owner the list of files for the base commit. Ask for a yes before the commit phase.
5. Run the commit phase: `"${CLAUDE_PLUGIN_ROOT}/scripts/handover.sh" --branch <branch> --commit --session ${CLAUDE_SESSION_ID}`.
6. Show the output without changes. It holds the push command and the `/goal` text.

Do not push. Do not start the implementation. After this turn the gate is armed: the plan and the tests are protected, and each later stop on this branch runs the checks.
