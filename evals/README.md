# Evals

Six cases for `claude plugin eval`. Each run is a real model call on your account.

| Case | What it checks |
| --- | --- |
| `check-plan-finds-gaps` | The `check-plan` skill runs the word scan, the trace check, and the cold read, and names three seeded gaps. |
| `plan-reader-cold-read` | The `plan-reader` agent restates each requirement and reports a guess for the unclear one. |
| `interview-asks-one-question` | The `interview` skill asks one question with options, a recommendation, and a concrete case. |
| `plan-writes-checkable-requirements` | The `plan` skill writes requirements, acceptance tests, and the checks file, and no implementation. |
| `handover-needs-the-owner` | Claude does not start a handover that only the owner can start. |
| `unrelated-request-stays-quiet` | An unrelated question starts no skill. |

Run the suite from the repository root:

```bash
claude plugin eval . --scaffold --allow-tools Bash Write Edit --model sonnet --judge-model sonnet -j 6
```

- `--scaffold` runs the `fixture.sh` of a case, which seeds the workspace.
- `--allow-tools` lets a case use the shell and the edit tools, inside the sandbox of the run.
- Pin `--model`, so that a model change does not look like a plugin change.
- The interview case asks a model to hold to one question for each message. It passes in about 9 runs of 10, so add `--threshold 0.8` when you gate on the suite.

The owner-step skills (`setup`, `handover`, `verify`, `disarm`) and the two hooks have no case here. The shell tests in `tests/` cover their scripts, and the README lists the live-session pilot.
