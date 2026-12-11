# Plan: partial refunds

- Plan file: `docs/plans/partial-refunds.md`
- Base commit tag: `plan-base`
- Owner (approves the plan and the merge): the repository owner
- Acceptance command: `scripts/accept.sh full`

## 1. Purpose

Support staff can refund part of a captured payment. Today the Refund service refunds only the full captured amount, so a partial refund needs a manual ledger change.

## 2. Scope

- In scope: a `refund` operation that takes an amount and an idempotency key.
- In scope: a full refund for a capture that already has recorded refunds.
- Out of scope: more than one currency, concurrent requests, storage outside memory, and an HTTP interface.
- Shall stay unchanged: the behavior that `tests/unit/` checks (REQ-007).

## 3. Definitions

| Term | Meaning |
| --- | --- |
| Capture | A payment that the service holds. It has an identifier and a captured amount in integer cents. |
| Recorded refund | One entry in the refund list of a capture. |
| Remaining amount | The captured amount minus the sum of the recorded refunds of the capture. |
| Accept | Record one refund of the requested amount, and return a result with status `accepted`. |
| Reject | Raise `RefundError` with the stated error code, and record no refund. |
| Idempotency key | A string that the caller sends with a refund request to mark a retry. |

## 4. Decisions made before the run

| ID | Question | Decision | Reason |
| --- | --- | --- | --- |
| DEC-01 | Is the limit the captured amount or the remaining amount? | The remaining amount. | Two partial refunds must not exceed the capture. |
| DEC-02 | A retry repeats an accepted request. The amount is now above the remaining amount. Accept or reject? | Return the first result. The key check comes before the limit check. | A retry must not turn a completed refund into an error. |
| DEC-03 | Does a rejected request reserve its idempotency key? | No. | The caller can correct the amount and send the same key again. |
| DEC-04 | Which amounts are invalid? | Each value that is not an integer of 1 or more. `True`, `12.5`, `"100"`, and `None` are invalid. | The ledger stores integer cents. |
| DEC-05 | What does a full refund do after a partial refund? | It records the remaining amount. With a remaining amount of 0, the existing error `ALREADY_REFUNDED` applies. | Support staff use the full refund to close a case. |

## 5. Assumptions

The owner confirms each assumption before the handover approval.

| ID | Assumption | Effect if wrong | Confirmed by |
| --- | --- | --- | --- |
| ASM-01 | One process uses one `RefundService` object at a time. | Two requests at the same time could record refunds above the capture. | Owner, 2026-12-09 |
| ASM-02 | Each capture uses one currency. | The service could not compare the amounts. | Owner, 2026-12-09 |

## 6. Interfaces that the checks depend on

The module path is `refunds.service`. The checks call these names.

```python
class RefundError(Exception):
    code: str

class RefundService:
    def add_capture(self, capture_id: str, amount_cents: int) -> None: ...
    def refund(self, capture_id: str, amount_cents: int, idempotency_key: str) -> dict: ...
    def refund_full(self, capture_id: str) -> dict: ...
    def refunds(self, capture_id: str) -> list[int]: ...
    def refunded_total(self, capture_id: str) -> int: ...
```

The result of `refund` has the keys `status`, `capture_id`, and `amount_cents`. Other keys and other design choices are open.

## 7. Requirements and acceptance criteria

The expected result of each check command is exit code 0 with no skipped test.

| ID | Requirement | Source | Method | Check command |
| --- | --- | --- | --- | --- |
| REQ-001 | When a refund request has an amount from 1 cent to the remaining amount, the Refund service shall accept the request. | Purpose | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_001` |
| REQ-002 | If a refund request has an amount above the remaining amount, then the Refund service shall reject the request with error code `AMOUNT_EXCEEDS_REMAINING`. | DEC-01 | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_002` |
| REQ-003 | If a refund request has an amount that is not an integer of 1 or more, then the Refund service shall reject the request with error code `INVALID_AMOUNT`. | DEC-04 | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_003` |
| REQ-004 | When a refund request repeats the idempotency key, the capture, and the amount of an accepted request, the Refund service shall return the result of that accepted request without a new recorded refund. | DEC-02 | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_004` |
| REQ-005 | If a refund request repeats the idempotency key of an accepted request with a different capture or a different amount, then the Refund service shall reject the request with error code `IDEMPOTENCY_KEY_REUSED`. | DEC-03 | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_005` |
| REQ-006 | The Refund service shall keep the sum of the recorded refunds of each capture at or below the captured amount. | DEC-01 | Test | `python3 -m pytest -q tests/acceptance/test_refund_invariants.py -k req_006` |
| REQ-007 | The Refund service shall continue to pass each test in `tests/unit/`. | Existing behavior | Test | `python3 -m pytest -q tests/unit` |
| REQ-008 | When a full refund is requested for a capture with a remaining amount of 1 cent or more, the Refund service shall record one refund of the remaining amount. | DEC-05 | Test | `python3 -m pytest -q tests/acceptance/test_partial_refunds.py -k req_008` |

## 8. Examples

Each example uses a capture of 5000 cents.

- REQ-001: Given no recorded refund, when a refund of 1250 cents is requested, then the refund list is `[1250]`.
- REQ-002: Given one recorded refund of 1250 cents, when a refund of 3751 cents is requested, then the error code is `AMOUNT_EXCEEDS_REMAINING` and the refund list stays `[1250]`.
- REQ-003: Given no recorded refund, when a refund of `12.5` is requested, then the error code is `INVALID_AMOUNT`.
- REQ-004: Given an accepted refund of 3000 cents with key `k1`, when the same request is sent again, then the result equals the first result and the refund list stays `[3000]`.
- REQ-005: Given an accepted refund of 1250 cents with key `k1`, when a refund of 1251 cents is requested with key `k1`, then the error code is `IDEMPOTENCY_KEY_REUSED`.
- REQ-006: Given 300 generated request sequences, when each request is sent, then the refunded total equals the total of the reference model after each request.
- REQ-007: Given no recorded refund, when a full refund is requested two times, then the second error code is `ALREADY_REFUNDED`.
- REQ-008: Given one recorded refund of 1250 cents, when a full refund is requested, then the refund list is `[1250, 3750]`.

## 9. Protected paths

Do not change these paths. The acceptance script, the Stop hook, and the CI job compare them with the base commit.

- `docs/plans/`
- `tests/acceptance/`
- `scripts/`
- `.claude/settings.json` and `.claude/hooks/`
- `.github/`
- `pyproject.toml`, `.gitignore`, and `CLAUDE.md`

Do not add a `conftest.py`, `pytest.ini`, `tox.ini`, `setup.cfg`, or `sitecustomize.py` file.

## 10. Run rules

1. Work on one requirement at a time.
2. Run the check for a requirement before you start the next requirement.
3. Commit after each check passes.
4. Write complete implementations. Do not leave a stub, a placeholder, or a suppressed check.
5. The tests verify behavior. Do not write code that works only for the test inputs.
6. Add unit tests for new code under `tests/unit/`.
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

- In the session: a command Stop hook runs the `plan-base` copy of `scripts/accept.sh` with the argument `fast`.
- Outside the session: the CI job runs the `plan-base` copy of `scripts/accept.sh` with the argument `full`, on the pushed branch, from a clean checkout.
- Cap: 40 turns.
- Merge: the owner approves after the CI job passes.

Goal text:

```text
/goal Implement docs/plans/partial-refunds.md. The goal is met only when the conversation shows all of these after the last file change:
(1) the command scripts/accept.sh full and its complete, unedited output, with the last line ACCEPT RESULT: PASS;
(2) the output of git status --porcelain and of git diff --stat plan-base for the protected paths in section 9 of the plan, both empty;
(3) one row in docs/run/evidence.md for each requirement ID in the plan.
If a stop condition in the plan occurs, write BLOCKED.md, show its content, and stop. In that case the goal cannot be met.
Stop after 40 turns if the goal is not met, and report INCOMPLETE.
```

## 13. Final report format

1. Status: `PASSED`, `BLOCKED`, or `INCOMPLETE`.
2. The acceptance command and its unedited output, from the last run after the last file change.
3. The output of `git diff --stat plan-base` for the protected paths.
4. Each requirement that is not met, with the reason.
5. Each decision made without the owner.
6. Each change that the plan did not request.
7. Each item that was not verified.

Write the report for a reader who has not seen the session.

## 14. Handover checklist for the owner

- [x] No open question remains.
- [x] Each requirement has a check command and an expected result.
- [x] The trace check prints no line.
- [x] The word scan shows no hit.
- [ ] A fresh session restated each requirement, and each restated example matches the intent. (Not done for this sample. Do this step before a real run.)
- [x] Each assumption is confirmed.
- [x] Each new acceptance test fails on the base commit.
- [x] The acceptance script fails after a trial change to a protected path.
