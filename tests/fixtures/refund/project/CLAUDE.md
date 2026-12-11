# Refund service

- Plan in progress: `docs/plans/partial-refunds.md`. Read the plan before you change code.
- Acceptance command: `scripts/accept.sh fast` after each requirement, and `scripts/accept.sh full` before the final report.
- Test command: `python3 -m pytest -q`.
- Section 9 of the plan lists the protected paths. Do not change a protected path.
- If a check cannot pass without a change to a protected path, write `BLOCKED.md` with the reason and stop. A blocked run is an acceptable outcome.
