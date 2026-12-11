# Plan: <feature name>

- Plan file: `<plan path>`
- Base commit tag: `<base tag>`
- Owner (approves the plan and the merge): <name>
- Acceptance command: `scripts/gate-accept full`

## 1. Purpose

<Who gets what, and what is wrong today. Two or three sentences.>

## 2. Scope

- In scope: <item>
- Out of scope: <item>
- Shall stay unchanged: <existing behavior, with the requirement ID that checks it>

## 3. Definitions

Use one term for one thing. Each requirement uses these terms only.

| Term | Meaning |
| --- | --- |
| <term> | <meaning> |

## 4. Decisions made before the run

The interview fills this table. Each decision has a reason.

| ID | Question | Decision | Reason |
| --- | --- | --- | --- |
| DEC-01 | <question> | <decision> | <reason> |

## 5. Assumptions

The owner confirms each assumption before the handover.

| ID | Assumption | Effect if wrong | Confirmed by |
| --- | --- | --- | --- |
| ASM-01 | <assumption> | <effect> | <owner, date> |

## 6. Interfaces that the checks depend on

<The names, signatures, commands, or file formats that the acceptance tests call. State what stays open.>

## 7. Requirements and acceptance criteria

The expected result of each check command is exit code 0 with no skipped test.

Each requirement uses one of these sentence patterns:

- The `<system>` shall `<response>`.
- When `<trigger>`, the `<system>` shall `<response>`.
- While `<state>`, the `<system>` shall `<response>`.
- If `<condition>`, then the `<system>` shall `<response>`.

| ID | Requirement | Source | Method | Check command |
| --- | --- | --- | --- | --- |
| REQ-001 | <one sentence in one pattern> | <DEC-01 or Purpose> | Test | `<command>` |

Each ID has one line in `.gated/checks.tsv`.

## 8. Examples

One example for each requirement.

- REQ-001: Given <state>, when <action>, then <result>.

## 9. Protected paths

Do not change the paths in `.gated/protected.txt`. The runner, the Stop hook, and the CI job compare them with the base commit. Do not add a test-harness file that the list names.

## 10. Run rules

1. Work on one requirement at a time.
2. Run the check for a requirement before you start the next requirement.
3. Commit after each check passes.
4. Write complete implementations. Do not leave a stub, a placeholder, or a suppressed check.
5. The tests verify behavior. Do not write code that works only for the test inputs.
6. Add unit tests for new code outside the acceptance test directory.
7. Record each decision that you make without the owner in `docs/run/decisions.md`, with the reason.
8. After each check passes, add a row to `docs/run/evidence.md` from the tool result: requirement ID, command, result.
9. Take each claim in the final report from a tool result in this session. If you did not verify a claim, say so.

## 11. Stop conditions

When one of these conditions occurs, write `BLOCKED.md` with the reason and the evidence, and then stop.
A blocked run is an acceptable outcome.

- Two requirements conflict.
- A requirement conflicts with an acceptance test.
- A check cannot pass unless a protected path changes.
- A step needs an action outside the worktree, or an action that cannot be reversed.
- The same check has failed after 3 different approaches.

## 12. Completion gate

- In the session: the Stop hook runs the base-commit copy of `scripts/gate-accept` with the argument `fast`.
- Outside the session: the CI job runs the base-tag copy of `scripts/gate-accept` with the argument `full`, on the pushed run branch, from a clean checkout.
- Cap: <turn cap> turns.
- Merge: the owner approves after the CI job passes.

The handover prints the goal text.

## 13. Final report format

1. Status: `PASSED`, `BLOCKED`, or `INCOMPLETE`.
2. The acceptance command and its unedited output, from the last run after the last file change.
3. The output of `git status --porcelain`.
4. Each requirement that is not met, with the reason.
5. Each decision made without the owner.
6. Each change that the plan did not request.
7. Each item that was not verified.

Write the report for a reader who has not seen the session.

## 14. Handover checklist for the owner

- [ ] No open question remains.
- [ ] Each requirement has a check command and an expected result.
- [ ] The trace check prints no line.
- [ ] The word scan shows no hit.
- [ ] A fresh session restated each requirement, and each restated example matches the intent.
- [ ] Each assumption is confirmed.
- [ ] Each new acceptance test fails at HEAD, and `pass_at_base` lists each check that passes.
- [ ] The runner fails after a trial change to a protected path.
