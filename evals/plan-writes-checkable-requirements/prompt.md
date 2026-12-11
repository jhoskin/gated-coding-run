---
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill]
---

The interview for my gated run is done. Write the plan now. The decisions:

- DEC-01: The refund limit is the remaining amount (captured amount minus recorded refunds). Reason: two partial refunds must not exceed the capture.
- DEC-02: An amount is invalid unless it is an integer of 1 or more. The service rejects it with error code INVALID_AMOUNT. Reason: the ledger stores integer cents.

The service is `src/service.py` (Python, tests run with `python3 -m pytest`). Write the plan, the acceptance tests, and the checks file. Do not implement the feature.
