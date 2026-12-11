---
description: Opt this repository in to gated runs. Writes .gated/, the runner copy, and the CI workflow.
argument-hint: "[plan path]"
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" *)
---

# Set up a gated run

Run each command below exactly as written. Add nothing to it: no `PATH=` prefix, no `; echo`, and no pipe. The permission rule of this skill matches only the plain command.

Set up this repository for a gated run. Plan path from the owner: `$ARGUMENTS`

1. If no plan path is given, ask the owner for it. A usual path is `docs/plans/<feature>.md`.
2. Ask where the acceptance tests go if `tests/acceptance` does not fit the repository.
3. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --plan <plan path>`. Add `--acceptance-dir <dir>` when needed.
4. Show the output without changes.
5. Ask the owner which test configuration files to protect (for example `pyproject.toml` or `package.json`), and add each one to `.gated/protected.txt`.
6. Tell the owner to add the toolchain steps to `.github/workflows/gated-accept.yml`.

Setup arms nothing. The next step is `/gated-run:interview`.
