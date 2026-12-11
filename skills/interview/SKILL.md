---
description: Interview the owner before a gated run, one question at a time, until no open decision remains. Use before the plan for an unattended coding run is written.
---

# Interview the owner

Find each decision that the request leaves open, and get the owner to make it. An unattended run guesses each decision that nobody made.

1. Read the request and the code that it touches before the first question. Do not ask about a fact that the code or the docs state.
2. Ask exactly one question in each message, with the AskUserQuestion tool. Give two to four options. Put your recommendation first, with the reason. Never send a list of several questions. End the message with that one question: add no second question, no follow-up question, and no preview of later questions. If the tool is not available, write the one question as text with the same parts, and wait for the answer.
3. In each question, say why it matters: name one concrete case where the options give different results.
4. When an answer opens a new question, ask it.
5. After each answer, record the decision in the decisions table of the plan (`plan` in `.gated/config.json`). Give it the next ID (`DEC-01`, `DEC-02`), the question, the decision, and the reason. If the plan does not exist, create it from `${CLAUDE_PLUGIN_ROOT}/templates/plan.md`.
6. Stop when no answer would change the plan. Then list each assumption that you still make, and ask the owner to confirm each one.

Do not accept "use your judgment" for a decision that cannot be undone. Give a recommendation and ask for a yes or a no.

The next step is `/gated-run:plan`.
