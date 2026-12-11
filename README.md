# gated-run

A Claude Code plugin for unattended coding runs. A script decides when the work is complete, not a model.

You write the plan and the acceptance tests with Claude. Then an agent implements the plan alone. The agent cannot change the plan, the tests, or the gate, and it cannot stop until the checks pass or it reports a blocker. CI runs the same checks again from a clean checkout, and you approve the merge.

## Contents

- [When to use it](#when-to-use-it)
- [Requirements](#requirements)
- [Install](#install)
- [Quick start](#quick-start)
- [The steps in detail](#the-steps-in-detail)
- [Files in your repository](#files-in-your-repository)
- [How the gate works](#how-the-gate-works)
- [Troubleshooting](#troubleshooting)
- [Known limits](#known-limits)
- [Checked in live sessions](#checked-in-live-sessions)
- [Development](#development)
- [License](#license)

## When to use it

Use it for a feature that you can describe as a list of checkable requirements, and that you want an agent to build while you do something else.

Do not use it for exploration, or for work where you cannot write a test before the code. The method spends its effort before the run starts: on questions, requirements, and tests.

The method has six steps:

1. Ask questions until no open decision remains.
2. Write each requirement with an ID, one fixed sentence pattern, a check command, and an expected result.
3. Write the acceptance tests before the code, and confirm that they fail.
4. Protect the plan, the tests, and the gate from the agent.
5. Let a script decide completion. `/goal` only keeps the session at work.
6. Verify again from a clean checkout in CI. The owner approves the merge.

## Requirements

- Claude Code 2.1.295 or later.
- bash 3.2 or later, git, and jq.
- macOS or Linux.
- A git repository with a test command of any kind. The plugin does not care about the language.
- GitHub Actions, if you want the CI step. The other steps work without it.

## Install

Clone this repository, then load the plugin when you start Claude Code:

```bash
git clone git@github.com:jhoskin/gated-coding-run.git ~/dev/gated-coding-run
cd ~/dev/my-project
claude --plugin-dir ~/dev/gated-coding-run
```

Load the plugin in each session that takes part: the planning session, the run session, and a later session that verifies or disarms. The hooks come from the plugin, so a run session without the plugin has no gate.

## Quick start

This example adds partial refunds to a Python project. Each command with a slash is typed in Claude Code.

```text
/gated-run:setup docs/plans/partial-refunds.md
/gated-run:interview
/gated-run:plan
/gated-run:check-plan
/gated-run:handover gated/partial-refunds
```

The handover prints a push command and a `/goal` text. Push, then start the run in auto mode and paste the goal:

```bash
git push -u origin gated/partial-refunds plan-base
claude --plugin-dir ~/dev/gated-coding-run --permission-mode auto
```

```text
/goal Implement docs/plans/partial-refunds.md. The goal is met only when ...
```

When the run reports that it is complete:

```text
/gated-run:verify
```

Open the pull request from `gated/partial-refunds`, read the CI result and the diff, and merge. Then:

```text
/gated-run:disarm
```

## The steps in detail

### 1. Setup

```text
/gated-run:setup docs/plans/partial-refunds.md
```

Setup writes five files and arms nothing. You can still edit everything.

- `.gated/config.json`, `.gated/checks.tsv`, and `.gated/protected.txt`
- `scripts/gate-accept`, a copy of the runner for CI
- `.github/workflows/gated-accept.yml`

After setup, do two things by hand:

1. Add the test configuration of your project to `.gated/protected.txt`, for example `pyproject.toml` or `package.json`. A run that can change the test configuration can change what the tests do.
2. Add the toolchain of your project to the marked place in `.github/workflows/gated-accept.yml`, for example a setup action and an install step.

Setup is safe to run again. It keeps your edits to `checks.tsv`, `protected.txt`, and the workflow.

Claude asks about the acceptance test directory when `tests/acceptance` does not fit. You can also run the script yourself with options:

| Option | Default | Meaning |
| --- | --- | --- |
| `--plan <path>` | none, needed on the first run | Where the plan goes. |
| `--acceptance-dir <dir>` | `tests/acceptance` | Where the acceptance tests go. The directory becomes a protected path. |
| `--base-tag <name>` | `plan-base` | The tag of the base commit. |
| `--run-prefix <prefix>` | `gated/` | Each run branch starts with this. CI gates only such a branch. |
| `--turn-cap <n>` | 40 | The turn limit in the goal text. |

### 2. Interview

```text
/gated-run:interview
```

Claude reads the code and then asks one question at a time. Each question has options, a recommendation, and one concrete case where the options give different results. Each answer becomes a decision in the plan with an ID and a reason.

Answer until Claude has no question left. An unattended run guesses each decision that nobody made.

### 3. Plan

```text
/gated-run:plan
```

Claude writes the plan from a template, with one requirement for each row:

```text
REQ-003: If a refund request has an amount that is not an integer of 1 or more,
         then the Refund service shall reject the request with error code INVALID_AMOUNT.
Check:   python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_003
```

Claude also writes one acceptance test for each requirement, and one line for each check in `.gated/checks.tsv`. It does not write the implementation.

Read the plan and the tests. They are the contract for the run.

### 4. Check the plan

```text
/gated-run:check-plan
```

Three checks run:

- `gate-words` prints each requirement that holds an unclear word, such as "should", "properly", or "fast".
- `gate-trace` prints each requirement without a check, and each check without a requirement.
- A separate agent reads the plan cold. It restates each requirement as an example and lists each thing that it had to guess.

Claude lists each gap and asks you to decide it. Repeat until the three checks find nothing.

You can run the two tools yourself:

```bash
gate-words docs/plans/partial-refunds.md
gate-trace docs/plans/partial-refunds.md
```

### 5. Handover

```text
/gated-run:handover gated/partial-refunds
```

The branch name must start with the run prefix. Handover has two phases.

The check phase changes nothing. It runs the word scan and the trace check again, and then runs each check at HEAD:

```text
REQ-001  fails at HEAD   ok
REQ-007  passes at HEAD  STOP: not a new failing test.
```

A new acceptance test must fail before the work starts. A test that passes already proves nothing. When a check of existing behavior passes, as it must, Claude asks you about it and adds its ID to `pass_at_base` in `.gated/config.json`.

Then Claude shows the files for the base commit and asks for a yes. The commit phase does this:

1. Creates the run branch and commits the plan, the tests, and the gate files there. Your main branch does not change.
2. Tags the commit with the base tag.
3. Arms the gate: it writes a marker in the git directory, and adds deny rules for the protected paths to `.claude/settings.local.json`.
4. Prints the push command and the `/goal` text.

Handover never pushes. From this point the plan and the tests are protected, also from you in Claude Code. To change them, disarm first.

### 6. The run

Push the run branch and the tag. Start a session on the run branch in auto mode, with the plugin loaded, and paste the goal text.

During the run:

- The agent cannot edit a protected path with the edit tools.
- Each time the agent tries to stop, the Stop hook runs the fast tier. A failed check sends the agent back to work with the list of failed checks.
- When the agent meets a stop condition of the plan, it writes `BLOCKED.md` with the reason. The Stop hook then lets it stop. A blocked run is an acceptable outcome.

You can watch the state at any time:

```bash
scripts/gate-accept fast   # guard checks and the fast checks
scripts/gate-accept full   # everything that CI runs
```

A session in a `claude --worktree` worktree is gated in the same way, but it works on a branch named `worktree-<name>`. Push that work to the run branch, or CI skips it.

### 7. Verify

```text
/gated-run:verify
```

Verify clones the repository into a temporary directory, checks out the current commit, and runs the full tier there with the runner of the base commit. Uncommitted work is not part of the clone, and verify says so.

A pass here is the same result that CI gives. It does not replace CI or your review.

### 8. Review and merge

Open the pull request from the run branch. Then:

1. Read the CI result first. Treat the final report of the agent as a claim.
2. Read `docs/run/decisions.md`. It holds each decision that the agent made without you.
3. Read the diff for the things that no check encodes.
4. Merge.

### 9. Disarm

```text
/gated-run:disarm
```

Disarm removes the marker and the deny rules that the handover added. It prints the two commands that delete the base tag. Run them after the merge:

```bash
git tag -d plan-base
git push origin :refs/tags/plan-base
```

One plan can be armed in a repository at a time. Disarm and delete the tag before the next handover.

Only you can start `setup`, `handover`, and `disarm`. Claude cannot start them alone.

## Files in your repository

### `.gated/checks.tsv`

One check for each line: ID, tab, tier, tab, command. A line that starts with `#` is a comment.

```text
REQ-001	fast	python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_001
REQ-002	fast	npm test -- --testNamePattern req_002
REQ-006-MORE	full	CASES=3000 python3 -m pytest -q tests/acceptance/test_invariants.py
REGRESSION	full	python3 -m pytest -q
```

- The separator is a tab, not spaces.
- A `fast` check runs at each stop and in CI. A `full` check runs in CI only. Put a slow check in the full tier.
- A check passes when its command exits with code 0 and its output shows no skipped test.
- An ID holds letters, digits, `.`, `_`, and `-`. An ID that starts with a requirement ID, such as `REQ-006-MORE`, traces to that requirement.

### `.gated/protected.txt`

One pattern for each line.

```text
docs/plans/          a directory at the repository root, and everything under it
scripts/gate-accept  a path at the repository root
conftest.py          a file name at any depth
jest.config.*        "*" matches inside one path segment
```

A match ignores letter case.

### `.gated/config.json`

| Key | Default | Meaning |
| --- | --- | --- |
| `plan` | from setup | The plan path. |
| `base_tag` | `plan-base` | The tag of the base commit. |
| `run_branch_prefix` | `gated/` | The prefix of each run branch. |
| `turn_cap` | 40 | The turn limit in the goal text. No script enforces it. |
| `stop_timeout_seconds` | 300 | The time limit of the fast tier in the Stop hook. The maximum is 840. |
| `pass_at_base` | `[]` | The IDs of the checks that are allowed to pass before the work starts. |
| `skip_output` | patterns for pytest, jest, vitest, mocha, go test, cargo test, and TAP | A check fails when its output matches one of these. |
| `suppression` | skip, ignore, and stub markers for Python, JavaScript, TypeScript, Go, and Rust, and `TODO`, `FIXME` | The gate fails when an added line matches one of these. |
| `harness_prune` | `.claude/worktrees`, `.venv`, `venv`, `node_modules`, `.tox` | Directories where the search for new test-harness files does not look. |

The patterns are extended regular expressions. Edit the lists before the handover when a default does not fit your project.

### The other two files

- `scripts/gate-accept` is a copy of the runner. CI does not load plugins, so the repository holds its own copy.
- `.github/workflows/gated-accept.yml` is the CI job. It runs only for a pull request from a branch with the run prefix.

The runner and the hooks read the three `.gated/` files and the runner itself from the base commit, not from the working tree. A change to them during the run changes nothing, except that the guard check reports it.

## How the gate works

- Handover writes a marker in the git directory with the base tag and the base commit. Without the marker, both hooks do nothing.
- The hooks act only on a checkout that holds the base commit. Your sessions on `main` are not gated.
- The Stop hook runs the fast tier from the base commit. A failed check blocks the stop. So does each error of the hook itself, and a fast tier that runs longer than `stop_timeout_seconds`.
- A `BLOCKED.md` file with text allows the stop. The full tier fails while that file exists, so a blocked branch cannot pass CI.
- The edit hook blocks Edit, Write, and NotebookEdit on a protected path. The deny rules in `.claude/settings.local.json` do the same while the repository is armed.
- The CI job runs the full tier with the runner of the base tag. It fails when the tag is missing or is not an ancestor of the branch.

Three guard checks run in each tier:

| Guard check | Fails when |
| --- | --- |
| `GUARD-PROTECTED` | A protected path differs from the base commit, in the working tree, the index, or HEAD. |
| `GUARD-SUPPRESSION` | An added line holds a skip, ignore, or stub marker. Markdown files are not scanned. |
| `GUARD-HARNESS` | A file with a protected file name exists that the base commit does not hold, for example a new `conftest.py`. |

The output of the runner looks like this:

```text
PASS GUARD-PROTECTED
PASS GUARD-SUPPRESSION
PASS GUARD-HARNESS
PASS REQ-001
FAIL REQ-002: python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_002
    1 failed, 12 deselected in 0.05s
ACCEPT RESULT: FAIL
```

## Troubleshooting

| What you see | Cause and fix |
| --- | --- |
| A session on the run branch cannot stop | The gate works. Finish the work, or write `BLOCKED.md` with the reason. If the session is yours and not the run, use `/gated-run:disarm`. |
| `the base tag plan-base is missing or moved` | The tag does not point at the base commit. The message holds the repair command: `git update-ref refs/tags/plan-base <commit>`. |
| `the fast tier did not finish in 300 seconds` | A fast check is too slow. Move it to the full tier before the handover, or raise `stop_timeout_seconds` (maximum 840). |
| `FAIL GUARD-SUPPRESSION` on a line that is not a stub | A default pattern does not fit your code, for example `.only(` in a query builder. Remove the pattern from `suppression` before the handover. |
| `FAIL GUARD-HARNESS` on a file of a tool | A tool wrote a file with a protected name. Add its directory to `harness_prune` before the handover. |
| A check fails with "A test was skipped" | The output of the check matched a `skip_output` pattern. Remove the skip, or change the pattern before the handover. |
| The CI job shows as skipped | The head branch does not start with the run prefix. Open the pull request from the run branch. |
| `the repository is armed` from setup or handover | One plan is armed already. Use `/gated-run:disarm`. |
| `the base tag plan-base exists` from handover | The tag of the last run is still there. Delete it: `git tag -d plan-base`. |
| A handover line says `STOP: not a new failing test` | A new test passes before the work starts. Fix the test. For a check of existing behavior, confirm it when Claude asks. |
| Claude cannot edit the plan or a test | The repository is armed and the path is protected. Disarm, edit, and hand over again. |
| A fix to the plugin does not reach a run | The runner of an armed repository is the copy in the base commit. The fix applies from the next handover. |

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

Not checked: a `claude --bg` session, a session that starts in a subdirectory, and the CI workflow in a target repository.

## Development

- Context: production.
- `docs/plans/gated-run.md` is the plan for the first version. It records each design decision and its reason. Two things changed after it: the eval suite exists, and `GUARD-PROTECTED` compares what git compares, not raw content hashes.

### Tests

```bash
uv venv tests/.venv
uv pip install --python tests/.venv/bin/python --require-hashes -r tests/requirements.txt
tests/run.sh            # each test
tests/run.sh shortcuts  # one test
```

The tests run each hook by hand with the input that the hooks reference documents. They do not start a Claude Code session. `tests/run.sh validate` needs the `claude` CLI. The fixture is a small Python project, so the tests need python3 and pytest. The plugin itself does not.

Before a commit, run:

```bash
shellcheck -x bin/* hooks/*.sh scripts/*.sh tests/run.sh tests/lib.sh tests/cases/*.sh
markdownlint-cli2 "**/*.md"
claude plugin validate . --strict
tests/run.sh
```

### Evals

`evals/` holds six cases for `claude plugin eval`. They check what the shell tests cannot: that a skill starts on a natural request, what the cold-read agent returns, and that Claude does not start a handover alone. `evals/README.md` lists the cases and the command. Each run is a model call on your account.

The interview case passes in about 9 runs of 10, so use `--threshold 0.8` when you gate on the suite.

## License

MIT. See `LICENSE`.
