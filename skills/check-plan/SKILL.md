---
description: Check the plan of a gated run for unclear words, for requirements without a check, and for gaps that a cold reader finds. Use after the plan and the acceptance tests are written.
---

# Check the plan

Check the plan at the path in `.gated/config.json` (key `plan`). Report each gap. Do not repair one without the owner.

1. Run `gate-words <plan>`. Each printed line is a requirement with a word to avoid.
2. Run `gate-trace <plan>`. Each printed line is a requirement without a check, or a check without a requirement.
3. Start the `gated-run:plan-reader` agent. Give it only the plan path. Do not give it your summary of the plan.
4. Compare each example that the agent restated with the intent of the owner. A difference is a gap.
5. List each gap in one table: source (words, trace, cold read), requirement ID, the gap, and a proposed change.
6. Ask the owner to decide each gap. Record each decision in the plan.

Repeat until the two tools print no line and the cold read finds no guess. The next step is `/gated-run:handover`.
