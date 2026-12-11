---
description: Write the plan for a gated run from the plugin template, with one checkable requirement per row, the acceptance tests, and the checks file. Use after the interview.
---

# Write the plan

Write the plan at the path in `.gated/config.json` (key `plan`). Use each section of `${CLAUDE_PLUGIN_ROOT}/templates/plan.md`, in its order.

Rules for the requirements table:

1. One requirement for each row, with the next ID (`REQ-001`, `REQ-002`).
2. Use one of these sentence patterns, and no other:
   - The `<system>` shall `<response>`.
   - When `<trigger>`, the `<system>` shall `<response>`.
   - While `<state>`, the `<system>` shall `<response>`.
   - If `<condition>`, then the `<system>` shall `<response>`.
3. Use one term for one thing. Put each term in the definitions table.
4. Give each requirement its source (a decision ID or the purpose), one check command, and the expected result.
5. Give one example for each requirement in the examples section.

Then write the checks, before any implementation:

1. Write one acceptance test for each requirement in the acceptance test directory. Put the requirement ID in the test name.
2. Add one line for each requirement to `.gated/checks.tsv`: ID, tab, `fast` or `full`, tab, command. Use `full` for a slow check.
3. Add one check that is not an example test where you can: generated cases against a small reference model.
4. Do not write the implementation.

The next step is `/gated-run:check-plan`.
