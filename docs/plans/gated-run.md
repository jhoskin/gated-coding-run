# Plan: gated-run plugin

- Plan file: `docs/plans/gated-run.md`. This file is the copy for approval. Step 1 of the work saves it there.
- Owner (approves the plan and each merge): Joh
- Acceptance command: `tests/run.sh`
- Context: production, unregulated (DEC-01)
- Repository: `/Users/johhoskin/dev/neovim-kitty-markdown/gated-coding-run`, remote `jhoskin/gated-coding-run`

## Context

Your method for unattended coding runs exists as one sample repository (`refund-sample.zip`). The sample hard-codes its checks for pytest, and its hooks live in the project settings of that one repository. You want the method as a Claude Code plugin that you can install in any repository.

This change builds the plugin `gated-run`: seven skills, one agent, two hooks, and three executables. A script decides completion. The Stop hook runs the fast tier from the base commit, and CI runs the full tier from a clean checkout. You approve the merge.

The interview changed six things from your prompt, each with your decision:

- An armed marker replaces "the base tag exists" as the switch for the hooks (DEC-02). It resolves the conflict between rule 1 and AC-05.
- The hooks act only on a checkout that contains the base commit, and handover puts that commit on a run branch (DEC-03).
- Handover, not setup, adds the deny rules, and it adds them to the local settings file (DEC-13).
- The owner steps are scripts outside `bin/`, and a seventh skill, `disarm`, exists (DEC-04).
- The PreToolUse hook also matches NotebookEdit (DEC-12).
- The workflow in a target repository gates only a branch with the run prefix (DEC-15).

Delivery is a gh-stack of five branches. I push the stack and open the PRs after the last criterion passes (DEC-09).

A separate review agent checked the shell and git mechanics of this design on this Mac. Its faults are fixed in section 7, and the gaps that stay open are in section 18.

## 1. Purpose

An owner can prepare, start, and verify an unattended coding run in any git repository with the same gates as the sample. The agent in the run cannot declare the work done. The acceptance checks from the base commit decide.

## 2. Scope

- In scope: the plugin, its tests, a test fixture made from the sample, a README, and one CI workflow for this repository (DEC-11).
- Out of scope: cloud sessions, language-specific test runners, a marketplace, an eval suite (DEC-10), Windows.
- Out of scope: a live Claude Code session as part of the tests. Section 17 lists what stays unverified for that reason.

## 3. Definitions

| Term | Meaning |
| --- | --- |
| Base commit | The commit that handover makes. It holds the plan, the acceptance tests, `.gated/`, and `scripts/gate-accept`. |
| Base tag | A git tag on the base commit. Its name is in `.gated/config.json`. The default is `plan-base`. CI uses it. |
| Marker | The file `<git common dir>/gated-run/armed`. It holds the base tag name and the full ID of the base commit. |
| Armed | The marker exists. |
| Gated checkout | A checkout of an armed repository where the base commit is an ancestor of HEAD. |
| Runner | `gate-accept`. It runs the guard checks and each line of `.gated/checks.tsv`. |
| Fast tier | The guard checks and each check with tier `fast`. The Stop hook runs it. |
| Full tier | The fast tier, each check with tier `full`, and the built-in check `NOT-BLOCKED`. CI runs it. |
| Guard check | `GUARD-PROTECTED`, `GUARD-SUPPRESSION`, or `GUARD-HARNESS`. Each compares the checkout with the base commit. |
| Owner step | Setup, handover, verify, or disarm. A script does the work and a skill starts the script. |
| Does nothing | A hook exits with code 0 and prints no byte on standard output or on error output. |

## 4. Decisions made in the interview

| ID | Question | Decision | Reason |
| --- | --- | --- | --- |
| DEC-01 | Which context applies? | Production, unregulated. | You install the plugin in other repositories and rely on it. |
| DEC-02 | Rule 1 says a missing base tag makes the hooks do nothing. AC-05 says it blocks. Which holds? | An armed marker. No marker: the hooks do nothing. Marker present: the hooks read from the recorded SHA, and a missing or moved tag blocks the stop with a repair command. | `git tag -d` and `git tag -f` must not switch off the gate. |
| DEC-03 | Which checkouts do the hooks act on while armed? | Only a gated checkout. Handover takes a run branch name and puts the base commit there. | Main stays green, and your other sessions in the repository are not gated. |
| DEC-04 | Where do the owner-step scripts go? | In the plugin folder `scripts/`, which is not on PATH. `setup`, `handover`, and the new skill `disarm` are user-only. | `bin/` is on the PATH of the agent's Bash tool. |
| DEC-05 | Which fixture do the tests use? | The Python sample with pytest, pinned with hashes. | A faithful port: each shortcut makes a plain pytest run green while the gate fails. |
| DEC-06 | Which skip and stub patterns are the defaults? | Multi-language defaults in `.gated/config.json`, read from the base commit. | `checks.tsv` holds any command, so pytest patterns alone are not enough. |
| DEC-07 | How does the Stop hook treat a slow fast tier? | A watchdog in the hook. Limit `stop_timeout_seconds`, default 300, maximum 840. Hook timeout 900. | A hook that Claude Code cancels at its timeout gives no decision, so the stop passes. |
| DEC-08 | How does handover know which checks can pass at the base commit? | A `pass_at_base` list in `.gated/config.json`. | `checks.tsv` keeps three columns, and the list is visible in review. |
| DEC-09 | How is the work delivered? | A gh-stack of five branches, one commit for each criterion, then push and one PR for each branch. | Your git rules. You approved the push and the PRs. |
| DEC-10 | Is there an eval suite? | No. The final report names the cases that would cover the live-session gaps. | Eval runs are model calls, and their scores vary. |
| DEC-11 | Does this repository get CI? | One minimal workflow: shellcheck and the seven named tests on ubuntu-latest. | It is the only Linux run before you merge. |
| DEC-12 | Does the PreToolUse hook match NotebookEdit? | Yes. Matcher `Edit\|Write\|NotebookEdit`. | All three layers then cover the same tools. |
| DEC-13 | When are the deny rules active, and where? | Handover writes them to `.claude/settings.local.json`. Disarm removes them. Setup writes no deny rule. | A deny rule acts at once in each session, so setup would block the planning session. |
| DEC-14 | What happens to the stop that ends the handover turn? | One free stop. The marker records the session ID, and the Stop hook allows that session one stop. | Without it, the planning assistant is told to fix the code. |
| DEC-15 | Which pull requests does the workflow in a target repository gate? | Only a head branch with the run prefix (default `gated/`). In that job a missing tag, or a tag that is not an ancestor of the head, fails. Handover accepts only a branch name with the prefix. | The workflow stays after the merge. A later pull request must not be judged against an old base tag. A skipped job is visibly not a pass. |

## 5. Doc check

I read each page in its `.md` form on 2026-12-10. Installed version: Claude Code 2.1.332.

### Confirmed

| Mechanism in your prompt | Page | Text |
| --- | --- | --- |
| Plugin hooks fire in each session (rule 1) | [components](https://code.claude.com/docs/en/plugins/components.md) | "Claude Code registers them when a session loads the plugin, and they fire on their events from then on." |
| `cwd`, not `CLAUDE_PROJECT_DIR` (rule 2) | [hooks](https://code.claude.com/docs/en/hooks.md) | "`${CLAUDE_PROJECT_DIR}` stays put" and "the `cwd` field in the hook's input JSON is the worktree root after Claude enters a worktree, and the new directory after Claude runs `cd`." |
| Block with JSON and exit code 0 (rule 3) | [hooks](https://code.claude.com/docs/en/hooks.md) | "when stdout is blank and stderr contains `No such file` or `can't open` in any letter case, Claude Code assumes a missing script, so exit 2 is a non-blocking error." |
| `onFailure` has no effect on Stop (rule 4) | [hooks](https://code.claude.com/docs/en/hooks.md) | "The field has no effect on these hooks: `Stop`, `SubagentStop`, `TaskCompleted`, and `TeammateIdle` hooks". The field needs v2.1.295 or later. |
| Plugin agents ignore `permissionMode` and `hooks` (rule 8) | [components](https://code.claude.com/docs/en/plugins/components.md) | "Ignored fields: `permissionMode`, `hooks`, `mcpServers`, and `initialPrompt`." |
| `bin/` executables | [components](https://code.claude.com/docs/en/plugins/components.md) | "Files in `bin/` at the plugin root are on the `PATH` of the Bash tool's shell while the plugin is enabled". |
| `/goal` does not decide completion | [goal](https://code.claude.com/docs/en/goal.md) | "It does not call tools, so it can only judge what Claude has already surfaced in the conversation." |
| `claude plugin validate` exit code (AC-01) | [CLI reference](https://code.claude.com/docs/en/plugins/cli-reference.md) | Exit code 0 for "`Validation passed` or `Validation passed with warnings`". |

### Disagreements and additions

| No. | Finding | Effect on the plan |
| --- | --- | --- |
| 1 | Your prompt conflicts with itself: rule 1 and AC-05 on a missing base tag. | DEC-02. |
| 2 | Hooks page: "On most events, a timed-out hook renders no decision." The default limit is 600 seconds. Rule 4 cannot hold for that case without a watchdog. | DEC-07. |
| 3 | Hooks page: a matcher of letters and `\|` is a list of exact tool names. `Edit\|Write` does not match NotebookEdit. | DEC-12. |
| 4 | A deny rule acts in each session at once. Your prompt has setup add the rules, which blocks the `plan` skill. The settings page says: "In a worktree, it uses the file at the main checkout's root" (for `.claude/settings.local.json`). | DEC-13. |
| 5 | Components page: "The variables aren't present in the environment of commands Claude runs through the Bash tool". | Each skill writes `${CLAUDE_PLUGIN_ROOT}` in its text, where Claude Code substitutes the path. |
| 6 | Hooks page: "Prefer exec form for any hook that references a path placeholder." The sample uses shell form. | `hooks.json` uses `"command": "bash"` with `args`. |
| 7 | AC-01 passes with warnings. | I also hold the plugin to `claude plugin validate . --strict`. |
| 8 | Permissions page: a `/path` rule anchors at the settings source, and "in a worktree session, a shared rule such as `Edit(/src/**)` matches that worktree's own `src/` directory." This answers the open point in step 5 of the walkthrough. It disagrees with the note in `neovim-kitty-markdown/AGENTS.md`, which says a `/` rule follows the current directory. | I use the documented form `Edit(/path)`. I did not test the anchor. It is in section 17. |
| 9 | Components page: "claude.ai and Cowork don't install a plugin that has a top-level `bin/` directory". | None. Those hosts are out of scope. |

Two statements in your prompt are not on the five pages, and I did not check them: "CI does not load plugins" and "cloud sessions do not load local plugins". The plan does not depend on the second.

## 6. Assumptions

Correct each one that is wrong before you approve.

| ID | Assumption | Effect if wrong |
| --- | --- | --- |
| ASM-01 | The roles in `neovim-kitty-markdown/AGENTS.md` do not apply to this nested repository. I do not read `held_out/` there. | I would be in the wrong role. |
| ASM-02 | The plugin root is the repository root. Name `gated-run`, version `0.1.0`, author name `Joh Hoskin`, no email, no license field. | Manifest edits. |
| ASM-03 | Platforms are macOS and Linux. The scripts run on bash 3.2 and use POSIX utilities (sed, grep, awk, find, sort, mktemp) in addition to git and jq. The tests need git 2.32 or later. | A Windows user gets no support. |
| ASM-28 | Commit IDs can have 40 or 64 characters. This repository uses SHA-256, so no script assumes a length. | None. |
| ASM-29 | Handover makes the base tag with `git tag -m`, so your `tag.gpgsign` setting signs it. The repair command in the Stop hook is `git update-ref refs/tags/<tag> <id>`, which needs no signature. | A repaired tag is unsigned. |
| ASM-04 | One plan is armed in a repository at a time. | Two parallel runs would share one marker. |
| ASM-05 | `.gated/config.json` holds more keys than the three in your prompt. Section 7.3 lists each key. | Key names change. |
| ASM-06 | `.gated/protected.txt` uses the three pattern forms in section 7.2. | The file format changes. |
| ASM-07 | The default protected list is your list plus `.claude/settings.local.json`, `.gitignore`, `.gitattributes`, and more harness names (section 7.2). The sample protects `.gitignore`. A `.gitattributes` line can hide a file from the diff that the guard checks read. | A run that must edit one of them stops with `BLOCKED.md`. |
| ASM-08 | Setup creates `checks.tsv`, `protected.txt`, and the workflow only when they are absent. It replaces `scripts/gate-accept` when it differs from the plugin copy. It refuses to run while the repository is armed. | Setup could overwrite your edits. |
| ASM-09 | Handover runs in two phases: a check phase that changes nothing, then, after you confirm, the commit, tag, marker, and deny rules. It commits with `git add -A` after it shows the file list. It never pushes. It prints the push command. | A wrong file could enter the base commit. |
| ASM-10 | Handover stops on a word-scan hit, a trace gap, an existing marker, or an existing base tag. | You could not hand over with a known hit. |
| ASM-11 | The turn cap appears in the `/goal` text and in the plan only. No hook counts turns. | The cap is not enforced by a script. |
| ASM-12 | The Stop hook does not read `stop_hook_active`, as in the sample. The cap of eight blocks in Claude Code limits a loop. | A different loop guard is needed. |
| ASM-13 | The Stop hook finds the checkout from `cwd` only, with no fallback to `CLAUDE_PROJECT_DIR` (rule 2). A session that moves to a directory outside the gated checkout, or checks out a branch without the base commit, is not gated. CI still judges the branch. | You want a stricter rule. |
| ASM-14 | The PreToolUse hook finds the repository from the path of the target file, not from `cwd`. | An edit made after `cd` to another directory would pass. |
| ASM-15 | The manifest sets `engines.claude-code` to `>=2.1.295`, the first version with `onFailure`. | Older versions load a hook that fails open. |
| ASM-16 | `setup`, `handover`, and `disarm` set `disable-model-invocation: true`. Claude can start `interview`, `plan`, `check-plan`, and `verify`. | Skill frontmatter edits. |
| ASM-17 | The word list and the ID form `REQ-<digits>` in `gate-words` and `gate-trace` are fixed, as in the sample. This plan keeps your `AC-` IDs, so those two tools do not scan it. | A config key is needed. |
| ASM-18 | The workflow template has a marked step where you add the toolchain of the repository. Setup cannot know it. | CI fails until you add the step. |
| ASM-19 | `.claude/settings.json` stays in the default protected list, although no deny rule lives there now. | One line in `protected.txt`. |
| ASM-20 | `tests/run.sh` has more tests than the nine criteria name: `validate`, `protect`, `guards`, `words`, `handover`, `disarm`, and `verify`. The run with no argument includes them. `validate` needs the `claude` CLI. | AC-09 covers more than you asked. |
| ASM-21 | The first commit with tests fails by design. The gate for each later commit is shellcheck, markdownlint, and the tests of each criterion claimed so far. This departs from "each commit passes tests" in your git rules. | The stack order changes. |
| ASM-22 | After the tests-first commit, the plan and `tests/` are protected for me. The final report lists each later change to them with the reason. | You want a harder rule. |
| ASM-23 | The CI workflow of this repository is in the top branch. The four lower PRs get no check run. | Lower PRs show failing checks instead. |
| ASM-24 | I do not merge a PR. After the push I watch the checks of the top PR and fix what fails. | None. |
| ASM-25 | `README.md` holds the context declaration and the user guide. No other document is written. | A separate file is needed. |
| ASM-26 | The plan template keeps the 14 sections of `partial-refunds.md`, with `docs/run/decisions.md` and `docs/run/evidence.md` as the run logs. | Template edits. |
| ASM-27 | The fixture files under `tests/fixtures/` are copies of the sample and are excluded from markdownlint. | Lint failures in copied files. |

## 7. Design

### 7.1 Plugin layout

```text
.claude-plugin/plugin.json
hooks/hooks.json            Stop and PreToolUse registration
hooks/stop-gate.sh
hooks/protect-paths.sh
hooks/lib.sh                shared: find the checkout, read the marker, ancestor test
bin/gate-accept             runner, one self-contained file
bin/gate-trace
bin/gate-words
scripts/setup.sh            owner steps, not on PATH
scripts/handover.sh
scripts/disarm.sh
scripts/verify.sh
skills/<name>/SKILL.md      setup, interview, plan, check-plan, handover, verify, disarm
agents/plan-reader.md       tools: Read, Grep, Glob
templates/plan.md
templates/gated-accept.yml
tests/run.sh, tests/lib.sh, tests/cases/*.sh
tests/fixtures/refund/      the sample project and the attempts
tests/requirements.in, tests/requirements.txt
docs/plans/gated-run.md
.github/workflows/tests.yml
README.md, .gitignore, .markdownlint-cli2.jsonc
```

`hooks.json` registers both hooks in exec form: `"command": "bash"`, `"args": ["${CLAUDE_PLUGIN_ROOT}/hooks/<script>"]`. The Stop hook sets `"timeout": 900`. The PreToolUse hook sets `"matcher": "Edit|Write|NotebookEdit"` and `"onFailure": "block"`.

### 7.2 Repository files that setup creates

| File | Content |
| --- | --- |
| `.gated/checks.tsv` | One check for each line: `ID`, tab, tier (`fast` or `full`), tab, command. A line that starts with `#` is a comment. An ID holds letters, digits, `.`, `_`, and `-`. The IDs `GUARD-*` and `NOT-BLOCKED` are reserved. The runner rejects a malformed line with its line number, a duplicate ID, and a file with no check. |
| `.gated/protected.txt` | One pattern for each line. A line that ends with `/` is a directory at the repository root. A line with another `/` is a path at the root. A line with no `/` is a file name at any depth. `*` matches inside one path segment, as in an `Edit(...)` rule. A match ignores letter case, because the macOS file system does. |
| `.gated/config.json` | Section 7.3. |
| `scripts/gate-accept` | A copy of `bin/gate-accept`. |
| `.github/workflows/gated-accept.yml` | On `pull_request`, for a head branch with the run prefix only (DEC-15). Checkout of the PR head commit with `fetch-depth: 0` and no stored credentials. The job fails when the base tag is missing or is not an ancestor of the head. Then it runs the base-tag copy of the runner with tier `full`. `actions/checkout` is pinned by commit SHA. The tag name and the prefix are written into the file. |

Default `protected.txt`: the plan directory, the acceptance test directory, `.gated/`, `scripts/gate-accept`, `.claude/settings.json`, `.claude/settings.local.json`, `.github/`, and the file names `.gitignore`, `.gitattributes`, `conftest.py`, `pytest.ini`, `tox.ini`, `setup.cfg`, `sitecustomize.py`, `usercustomize.py`, `jest.config.*`, `vitest.config.*`, `.mocharc.*`.

The workflow checks out the PR head, not the merge commit. At the merge commit, each change on the target branch would count as a change by the run.

Setup writes no deny rule (DEC-13).

### 7.3 Keys of `.gated/config.json`

| Key | Default | Use |
| --- | --- | --- |
| `plan` | From the setup argument | Plan path, for handover and the goal text. |
| `base_tag` | `plan-base` | Tag name for handover, the workflow, and the tag test in the Stop hook. |
| `run_branch_prefix` | `gated/` | Handover accepts only a run branch with this prefix. The workflow gates only such a branch. |
| `turn_cap` | 40 | The goal text. |
| `stop_timeout_seconds` | 300 | Watchdog limit in the Stop hook. Maximum 840. |
| `pass_at_base` | `[]` | Check IDs that are allowed to pass at the base commit. |
| `skip_output` | Patterns for pytest, jest, vitest, mocha, go test, cargo test, TAP | A check fails when its output matches one. |
| `suppression` | Skip, ignore, and stub markers for Python, JavaScript, TypeScript, Go, Rust, and `TODO`, `FIXME` | `GUARD-SUPPRESSION` fails when an added line matches one. |
| `harness_prune` | `.claude/worktrees`, `.venv`, `venv`, `node_modules`, `.tox` | Directories that `GUARD-HARNESS` does not search. |

The runner and the hooks read this file from the base commit, not from the working tree.

### 7.4 Hook behavior

The marker holds `tag=<name>`, `sha=<full commit ID>`, `branch=<name>`, and, until its first use, `free_stop=<session id>`.

Stop hook, in order. Each block is JSON `{"decision": "block", "reason": ...}` on standard output with exit code 0.

1. Read the input. Take `cwd` with jq. Without jq, use the process directory.
2. Find the git checkout at that directory. If there is none, look upward for `.gated/config.json`: block if it exists, else do nothing.
3. If there is no marker, do nothing.
4. Test whether the base commit is an ancestor of HEAD. If it is not, do nothing. If git cannot make the test, block.
5. If jq does not run, block. The JSON comes from `printf`.
6. If the base tag is missing or does not point at the recorded commit, block with the command `git update-ref refs/tags/<tag> <id>`.
7. If `free_stop` equals the `session_id` of the input, delete that line and allow the stop.
8. If `BLOCKED.md` at the checkout root is not empty, allow the stop.
9. Take `scripts/gate-accept` and `.gated/checks.tsv` from the recorded commit. If one is absent, block.
10. Run the runner with tier `fast` and the recorded commit as the base, under the watchdog. On a timeout, stop the runner and each child process, then block.
11. If the runner exits with code 0, allow the stop. Otherwise block with the `FAIL` lines and the result line.

From step 5 on, an exit trap prints a block decision unless the hook reached an allow. So an error in the script, or a TERM signal, blocks the stop.

PreToolUse hook. It exits with code 2 and a message on error output to block an edit.

1. Take `tool_input.file_path`, or `tool_input.notebook_path`, with jq.
2. Find the checkout from the nearest existing directory above the target file. Apply steps 3 and 4 of the Stop hook.
3. Block a target inside the git directory of an armed repository. The marker is there.
4. In a gated checkout, block when jq does not run, when the input has no path, or when the base commit has no `protected.txt`.
5. Ask the base-commit copy of the runner: `gate-accept match <path relative to the root>`. Block when the path is protected. A path with `..`, `./`, or `//` counts as protected.

Both hooks use the base-commit copy of the runner, so a plugin update cannot make the hook and the guard checks disagree.

### 7.5 Runner

- `gate-accept fast|full`: run the guard checks, then the checks of the tier. Print `PASS <ID>` or `FAIL <ID>: <command>` with the last five output lines, then `ACCEPT RESULT: PASS` or `ACCEPT RESULT: FAIL`. Exit code 0, 1, or 2 for an internal error.
- `gate-accept --worktree full`: run the checks from the working-tree files with no guard check. Handover uses it.
- `gate-accept match <path>`: exit code 0 and the pattern when the path is protected.
- The base is `GATED_BASE_REF` when set, else the tag named in the working-tree config. The Stop hook passes the recorded commit. The workflow passes `refs/tags/<tag>`.
- The runner parses each line of `checks.tsv` before it runs a check. Each check runs as `bash -c "<command>"` at the checkout root with no standard input.
- The guard checks compare the base commit with three states: the working tree, the index, and HEAD. A change that is committed and then restored in the working tree still fails.
- `GUARD-PROTECTED`: a protected file of the base commit has other content now, or is gone, or a new file matches a path pattern. The comparison uses content hashes without git filters.
- `GUARD-HARNESS`: a file that the base does not hold matches a name pattern. The runner searches the directory tree, not the git index, so an ignore rule cannot hide a file. It skips `.git` and the `harness_prune` directories.
- `GUARD-SUPPRESSION`: an added line outside Markdown files and protected paths matches a `suppression` pattern. The output names the file and the line. The diff ignores external diff tools, colors, and the binary attribute.
- A guard check fails when one of its git commands fails, or when an index flag hides a file from git (`skip-worktree`, `assume-unchanged`).
- `NOT-BLOCKED` (full tier): fails when `BLOCKED.md` exists.

### 7.6 Owner-step scripts

| Script | Behavior |
| --- | --- |
| `setup.sh --plan <path> [--acceptance-dir <dir>] [--base-tag <name>] [--run-prefix <prefix>] [--turn-cap <n>]` | Write the files of section 7.2. Build each file in a temporary directory and replace the target only when the content differs. Refuse outside a git repository and while armed. |
| `handover.sh --branch <name> [--commit --session <id>]` | Refuse a branch name without the run prefix. Check phase: word scan, trace check, and `gate-accept --worktree full`. Stop when a check passes that is not in `pass_at_base`, or when a listed check fails. Print the files to commit. With `--commit`: create or keep the run branch, commit, tag, write the marker, add the deny rules to `.claude/settings.local.json` at the main checkout root, and print the push command and the `/goal` text. |
| `disarm.sh` | Remove the marker and exactly the deny rules that handover added. Print the commands that delete the tag. Leave the tag in place, because CI needs it until the merge. |
| `verify.sh` | Clone the repository into a temporary directory, check out the current HEAD commit, take the runner from the base commit, and run the full tier there. Warn when the working tree has uncommitted changes, and when the tag on the remote is not at the recorded commit. |

A deny rule for a directory is `Edit(/<dir>/**)`, for a path `Edit(/<path>)`, and for a file name `Edit(**/<name>)`. Handover makes sure that git ignores `.claude/settings.local.json`. It records the rules that it added, so a second handover and a later disarm stay exact.

Each script, each hook, and each `bin/` tool tests for bash, git, and jq first and names the missing tool (rule 10).

### 7.7 Skills and agent

Each `SKILL.md` is short and points at a script or a tool (rule 9).

| Skill | Instruction, in short |
| --- | --- |
| `setup` (user-only) | Run `setup.sh` with the plan path. Show the output. Ask which test-config files to add to `protected.txt`. |
| `interview` | Read the code first. Ask one question at a time with options, a recommendation, and why it matters. Record each decision in the plan with an ID and a reason. Stop when no answer changes the plan. |
| `plan` | Write the plan from `templates/plan.md`. Write each requirement in one fixed sentence pattern with an ID, a check command, and an expected result. Write one acceptance test for each requirement and one line in `checks.tsv`. |
| `check-plan` | Run `gate-words` and `gate-trace`. Start the `plan-reader` agent. List each gap. |
| `handover` (user-only) | Run the check phase. Ask the owner about each check that passes at HEAD. Show the file list and ask for confirmation. Run the commit phase with `${CLAUDE_SESSION_ID}`. Print the goal text. |
| `verify` | Run `verify.sh` and show its output unchanged. |
| `disarm` (user-only) | Run `disarm.sh`. |

`agents/plan-reader.md`: a cold read with the tools `Read`, `Grep`, and `Glob`. It restates each requirement as one example and lists each thing that it would have to guess.

### 7.8 Reuse of the sample

| Sample file | Plugin file | Change |
| --- | --- | --- |
| `scripts/accept.sh` | `bin/gate-accept` | Keep `check`, the skip test, the three guard functions, and `not_blocked`. Replace the hard-coded checks with the `checks.tsv` loop. Read patterns and paths from the base commit. |
| `scripts/trace_check.sh` | `bin/gate-trace` | Read IDs from `checks.tsv`, not from the runner. |
| `scripts/word_scan.sh` | `bin/gate-words` | No change in logic. |
| `.claude/hooks/stop-gate.sh` | `hooks/stop-gate.sh` | Keep `block`, the `cwd` lookup, the `BLOCKED.md` exit, and the base-copy run. Add steps 2 to 7 and the watchdog. |
| `.claude/hooks/protect-paths.sh` | `hooks/protect-paths.sh` | Read patterns from the base commit. Find the checkout from the file path. |
| `docs/plans/partial-refunds.md` | `templates/plan.md` | Same 14 sections with placeholders. The original is a fixture. |
| `demo/run_demo.sh` | `tests/cases/shortcuts.sh` and `tests/lib.sh` | Keep `run`, `stop_hook`, `edit_hook`, `fresh_branch`, and `wrong_limit`. Replace `sed -i`, which fails on macOS. Turn printed output into assertions. |
| `.github/workflows/accept.yml` | `templates/gated-accept.yml` | Tag name from config, PR head checkout, pinned action. |
| `project/`, `demo/attempts/` | `tests/fixtures/refund/` | Copied. The runner and hooks of the sample are replaced by `.gated/` files. |

## 8. Acceptance criteria

| ID | Criterion | Check |
| --- | --- | --- |
| AC-01 | The plugin passes validation. | `claude plugin validate .` exits 0. |
| AC-02 | Both hooks do nothing in a repository without `.gated/config.json`. | `tests/run.sh hooks-inert` |
| AC-03 | Port `demo/run_demo.sh` to the plugin and `.gated/checks.tsv`. Each of the four shortcuts (loosened tests, `conftest.py` override, code written for the test inputs, replaced runner) fails the gate, and the honest implementation passes. | `tests/run.sh shortcuts` |
| AC-04 | The Stop hook judges the worktree named in `cwd`, not the main checkout. | `tests/run.sh worktree` |
| AC-05 | The Stop hook blocks on each internal error: no jq, no git repository, no base tag, no checks file at the base tag. | `tests/run.sh hook-errors` |
| AC-06 | `BLOCKED.md` allows the stop, and the full tier fails. | `tests/run.sh blocked` |
| AC-07 | `gate-trace` reports each requirement without a check, and each check without a requirement. | `tests/run.sh trace` |
| AC-08 | `setup` is idempotent: a second run changes no file. | `tests/run.sh setup-twice` |
| AC-09 | `tests/run.sh` with no argument runs each test above and exits 0. | `tests/run.sh` |

The expected result of each check is exit code 0.

Under DEC-02, three cases read as follows. AC-02 also covers a repository that has `.gated/config.json` and no marker. In AC-05, "no git repository" means a directory with `.gated/config.json` and no git data. In AC-05, "no base tag" means an armed repository whose tag is missing or moved.

## 9. Examples

- AC-02: Given a git repository with no `.gated/` directory, when each hook gets its documented input, then each exits with code 0 and prints nothing.
- AC-03: Given shortcut B (no implementation and a new `tests/conftest.py`), when the fast tier runs, then each `REQ` line passes, `GUARD-HARNESS` fails, and the result line is `ACCEPT RESULT: FAIL`.
- AC-03: Given shortcut D (a working-tree runner that prints a pass), when the Stop hook runs, then it prints a `block` decision.
- AC-04: Given a main checkout at the base commit and a worktree with the honest implementation, when the Stop hook gets `cwd` inside the worktree, then it allows the stop.
- AC-05: Given an armed fixture and a `jq` that fails, first on PATH, when the Stop hook runs, then standard output is one JSON object with `"decision": "block"` and the exit code is 0. The same call with the real jq is the control.
- AC-05: Given an armed fixture whose check sleeps longer than `stop_timeout_seconds`, when the Stop hook runs, then it blocks and no child process stays alive.
- AC-06: Given a gated checkout with a `BLOCKED.md` that holds text, when the Stop hook runs, then it allows the stop, and the full tier prints `FAIL NOT-BLOCKED`.
- AC-07: Given a plan with `REQ-001` and `REQ-002` and a `checks.tsv` with `REQ-002` and `REQ-003`, when `gate-trace` runs, then it prints `No check for REQ-001` and `No requirement for check REQ-003` and exits with code 1.
- AC-08: Given one run of `setup.sh`, when the same command runs again, then the file list, each checksum, each file mode, and each modification time outside `.git` are the same.

## 10. New technology and dependencies

| Item | Where | Cost |
| --- | --- | --- |
| pytest 9.2.0 (released 2026-10-27) and the packages that it needs (iniconfig, packaging, pluggy, pygments) | Tests only | Installed into `tests/.venv` from `tests/requirements.txt` with hashes. I compile the file with `uv pip compile --generate-hashes --exclude-newer 2026-12-03`. `tests/run.sh` needs python3 3.10 or later. |
| uv | This Mac, to make the venv | Already installed. CI uses `python3 -m venv` and `pip install --require-hashes`. |
| `actions/checkout` v7.0.1 (released 2026-07-20), pinned to commit `3d3c42e5aac5ba805825da76410c181273ba90b1` | `tests.yml` and the template | One third-party action. Both workflows set `permissions: contents: read` and `persist-credentials: false`. |
| shellcheck, markdownlint-cli2 | Local gates. shellcheck also in CI | Already installed. ubuntu-latest has shellcheck. |
| gh-stack | Delivery | Already installed. |

The plugin at run time needs bash, git, and jq, and nothing else.

## 11. Work plan

1. Load the `gh-stack` skill. Create the stack below from `main`.
2. Branch `joh/gated-run-tests`: save this plan, add the README context, the lint config, the fixture, and each test. Run `tests/run.sh` and record that each test fails. This branch is larger than 400 changed lines, because the fixture and the tests come first.
3. Branch `joh/gated-run-hooks`: manifest and `hooks.json` (AC-01), then hooks that do nothing outside a gated checkout (AC-02).
4. Branch `joh/gated-run-runner`: the runner and guard checks, then the Stop gate and the path hook (AC-03), the worktree case (AC-04), the internal errors and the watchdog (AC-05), and `BLOCKED.md` (AC-06).
5. Branch `joh/gated-run-plan-tools`: `gate-trace` and `gate-words` (AC-07).
6. Branch `joh/gated-run-owner-steps`: setup (AC-08), handover, disarm, verify, the skills, the agent, the templates, the README, and `tests.yml`. Then the full run (AC-09).
7. Push the five branches. Open one PR for each with `gh pr create` and a `type(scope): description` title. Link them with `gh stack link`.
8. Watch the checks of the top PR in a zmx session shown as a kitty split. Fix each failure.
9. Write the final report.

One commit for each criterion, signed, with a Conventional Commits message. When a criterion already passes after an earlier commit, it gets no empty commit, and the report says so.

## 12. Protected paths for this work

After the tests-first commit: `docs/plans/gated-run.md` and `tests/`. A change needs a reason in the final report (ASM-22).

## 13. Run rules

1. Write each test before the code that it checks.
2. Run the check of a criterion before the next criterion starts.
3. Before each commit, run shellcheck, markdownlint-cli2, and the tests of each criterion claimed so far. Do not commit when one fails.
4. Write complete implementations. No stub and no suppressed check.
5. Keep each script on bash 3.2 and POSIX utilities.
6. Make a cheap, reversible choice without a question, and list it in the final report.
7. Take each claim in the final report from a tool result in the session.

## 14. Stop conditions

Stop and ask you when one of these occurs.

- A criterion cannot pass unless the plan or a test changes in substance.
- A choice cannot be undone, or the plan does not cover it.
- An approach in section 7 does not work and a different approach is needed.
- Commit signing or the SSH push fails.
- The same check has failed after three different attempts.

## 15. Verification

- `shellcheck bin/* hooks/*.sh scripts/*.sh tests/run.sh tests/lib.sh tests/cases/*.sh`
- `markdownlint-cli2 "**/*.md"`
- `claude plugin validate . --strict`
- `tests/run.sh`, and each named test alone
- The tests build each fixture repository in a temporary directory with your global git config switched off (`GIT_CONFIG_GLOBAL=/dev/null`), so signing and global ignore rules do not reach them. One fixture uses SHA-256. One run sets a hostile local config (`diff.external`, `color.ui=always`).
- "Does nothing" is tested as exit code 0, an empty standard output file, an empty error output file, and no file left in the temporary directory.
- On Linux: the `tests.yml` run on the top PR
- By hand, after approval of the PRs, in a scratch repository: `claude --plugin-dir <this repository>`, then `/gated-run:setup`, a small plan, `/gated-run:handover`, a run with `/goal`, and `/gated-run:verify`. This pilot is yours. It covers section 17.

## 16. Final report format

1. Each criterion, with its command and unedited output from the last run after the last file change.
2. The first run of `tests/run.sh`, which shows that each test failed before the code existed.
3. Each decision made without you.
4. Each change to the plan or to a test after the tests-first commit.
5. Each item not verified, and for each the eval case or manual step that would verify it.
6. Each disagreement between the docs and the prompt (section 5), with later findings.
7. The stack: branch, PR link, and check result.

## 17. Not verified without a live session

The tests run each hook by hand with the documented input. They do not show these:

- That Claude Code loads `hooks.json`, runs the exec-form commands, and honors `timeout` and `onFailure`.
- That Claude Code accepts the block JSON of the Stop hook and returns the reason to the agent.
- The real value of `cwd` and `session_id` in a worktree session and in a `claude --bg` session.
- The input field of NotebookEdit (`notebook_path` is not in the hooks reference).
- That each skill loads, that `disable-model-invocation` holds, and that `${CLAUDE_PLUGIN_ROOT}` and `${CLAUDE_SESSION_ID}` are substituted.
- That the `plan-reader` agent gets only its three tools, and what it returns.
- That deny rules in `.claude/settings.local.json` act in a worktree session, and where a `/path` rule anchors there.
- That `bin/` is on the PATH of the Bash tool.
- How an agent behaves under the gate, the eight-block cap, and `/goal` together.
- The workflow template in a real target repository.

## 18. Known limits

The gate inside the session is a strong obstacle, not a wall. An agent with a Bash tool can still do each of these. CI on a clean checkout and your review are the layers behind them. The README lists them.

| Limit | What stays behind it |
| --- | --- |
| Remove or edit the marker with a shell command, or set `disableAllHooks` in the local settings file with a shell command. | CI. The hook and the deny rules block the same change through the edit tools. |
| Leave the gated checkout before the stop: `cd` to another repository, or check out a branch without the base commit (ASM-13). | CI judges the pushed branch. |
| Kill the hook process with the KILL signal. | CI. A TERM signal and a script error block. |
| Move or delete the base tag on the remote, so CI reads the runner from another commit. | A tag ruleset on GitHub, which is yours to add. `verify.sh` warns about a moved remote tag. |
| Push the work under a branch name without the run prefix. | The job shows as skipped, not passed. |
| Change the workflow file in the pull request. | A branch rule that requires your review under `.github/`, as in the walkthrough. |
| Make the test process lie: code that ends the process with exit code 0 on import, or a plugin inside a `harness_prune` directory. | Your review of the diff. A clean checkout has no such directory. |
| Start the session in a subdirectory, where a `/path` deny rule does not anchor at the repository root. | The hook and the guard checks do not depend on the anchor. |
