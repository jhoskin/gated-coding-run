# gated-run

A Claude Code plugin for unattended coding runs. A script decides when the work is complete, not a model.

The method has six steps:

1. Ask questions until no open decision remains.
2. Write each requirement with an ID, one fixed sentence pattern, a check command, and an expected result.
3. Write the acceptance tests before the code, and confirm that they fail.
4. Protect the plan, the tests, and the gate from the agent.
5. Let a script decide completion. `/goal` only keeps the session at work.
6. Verify again from a clean checkout in CI. The owner approves the merge.

## Context

- Production, unregulated.
- The plan for the first version is `docs/plans/gated-run.md`. It records each design decision and its reason.

## Requirements

- Claude Code 2.1.295 or later (the edit hook uses `onFailure`).
- bash 3.2 or later, git, and jq. Nothing else at run time.
- macOS or Linux.

## Install

Load the plugin for one session from a clone of this repository:

```bash
claude --plugin-dir /path/to/gated-coding-run
```

## Use

| Step | Command | What it does |
| --- | --- | --- |
| 1 | `/gated-run:setup docs/plans/<feature>.md` | Writes `.gated/`, `scripts/gate-accept`, and `.github/workflows/gated-accept.yml`. Arms nothing. |
| 2 | `/gated-run:interview` | Asks one question at a time and records each decision in the plan. |
| 3 | `/gated-run:plan` | Writes the plan, the acceptance tests, and `.gated/checks.tsv`. |
| 4 | `/gated-run:check-plan` | Runs the word scan and the trace check, and starts a cold read of the plan. |
| 5 | `/gated-run:handover gated/<feature>` | Proves that each new test fails, makes the base commit and tag on the run branch, and arms the gate. |
| 6 | Push, then start the run with the printed `/goal` text | The agent works. The Stop hook runs the fast tier at each stop. |
| 7 | `/gated-run:verify` | Runs the full tier in a fresh clone with the runner of the base commit. |
| 8 | Review the CI result and the pull request, then merge | The owner decides. |
| 9 | `/gated-run:disarm` | Removes the marker and the deny rules. Prints the commands that delete the tag. |

Only the owner can start `setup`, `handover`, and `disarm`.

## Files in your repository

| File | Content |
| --- | --- |
| `.gated/checks.tsv` | One check for each line: ID, tab, tier (`fast` or `full`), tab, command. Any command works. |
| `.gated/protected.txt` | One protected path pattern for each line. The file explains the three forms. |
| `.gated/config.json` | The plan path, the base tag, the run branch prefix, the turn cap, the Stop hook limit, and the pattern lists. |
| `scripts/gate-accept` | A copy of the runner, because CI does not load plugins. |
| `.github/workflows/gated-accept.yml` | The CI job. Add the toolchain of your repository to it. |

The runner and the hooks read these files from the base commit, not from the working tree.

## How the gate works

- Handover writes a marker in the git directory with the base tag and the base commit. Without the marker, both hooks do nothing.
- The hooks act only on a checkout that holds the base commit. Your sessions on `main` are not gated.
- The Stop hook runs `scripts/gate-accept fast` from the base commit. A failed check blocks the stop. So does each error of the hook itself, and a fast tier that runs longer than `stop_timeout_seconds`.
- A `BLOCKED.md` file with text allows the stop. The full tier fails while that file exists, so a blocked branch cannot pass CI.
- The edit hook blocks Edit, Write, and NotebookEdit on a protected path. Deny rules in `.claude/settings.local.json` do the same while the repository is armed.
- Three guard checks run in each tier. `GUARD-PROTECTED`: no protected path differs from the base commit. `GUARD-SUPPRESSION`: no added line holds a skip or stub marker. `GUARD-HARNESS`: no new test-harness file exists.
- A check also fails when its output shows a skipped test (`skip_output` in the config).
- The CI job gates only a pull request from a branch with the run prefix. On another branch the job is skipped.

## Known limits

The gate inside the session is a strong obstacle, not a wall. An agent with a shell can still do each of these. CI on a clean checkout and your review are the layers behind them.

- Remove the marker, or switch off hooks in the local settings file, with a shell command.
- Leave the gated checkout before it stops: `cd` to another repository, or check out a branch without the base commit.
- Kill the hook process with the KILL signal.
- Move or delete the base tag on the remote. Add a tag ruleset on GitHub to prevent this. `/gated-run:verify` warns about a moved remote tag.
- Push the work under a branch name without the run prefix. The CI job then shows as skipped, not as passed.
- Change the workflow file in the pull request. Add a branch rule that requires your review under `.github/`.
- Make the test process lie, for example with code that ends the process with exit code 0. Read the diff.
- Hide a change from git with a filter in `.git/config`. The guard checks compare what git compares.
- Start the session in a subdirectory. A deny rule then anchors there, not at the repository root. The hook and the guard checks do not depend on the anchor.

The guard checks match patterns. They do not stop each possible shortcut.

## Checked in live sessions

A pilot on 2026-12-10 with Claude Code 2.1.332 ran each of these in a real session (`claude -p` with `--plugin-dir`):

- Each owner-step skill runs its script, and `${CLAUDE_PLUGIN_ROOT}` and `${CLAUDE_SESSION_ID}` are replaced.
- The handover session gets its one free stop. Each later stop on the run branch is gated.
- The Stop hook blocks with its reason, and the agent receives the reason.
- The edit hook blocks Write and NotebookEdit on a protected path. The deny rules block the same edit when the local settings load.
- A session in a `claude --worktree` worktree is judged by that worktree, and the deny rules act there.
- A tool in `bin/` runs by its bare name.
- The `plan-reader` agent uses only its read tools.
- A run with the printed `/goal` text ends when the full tier passes. A run on a check that cannot pass writes `BLOCKED.md` and ends.

Two things to know from the pilot:

- A `claude --worktree` session works on a branch named `worktree-<name>`. That name has no run prefix, so CI skips it. Push the work to the run branch, or open the pull request from a branch with the prefix.
- The runner of an armed repository is the copy in the base commit. A later fix to the plugin does not reach a run that is already armed.

Not checked: a `claude --bg` session, and a session that starts in a subdirectory.

## Tests

```bash
uv venv tests/.venv
uv pip install --python tests/.venv/bin/python --require-hashes -r tests/requirements.txt
tests/run.sh            # each test
tests/run.sh shortcuts  # one test
```

The tests run each hook by hand with the input that the hooks reference documents. They do not start a Claude Code session. `tests/run.sh validate` needs the `claude` CLI.

## Evals

`evals/` holds six cases for `claude plugin eval`. They check what the shell tests cannot: that a skill starts on a natural request, what the cold-read agent returns, and that Claude does not start a handover alone. `evals/README.md` lists the cases and the command. Each run is a model call on your account.

The interview case passes in about 9 runs of 10, so use `--threshold 0.8` when you gate on the suite.

## License

MIT. See `LICENSE`.
