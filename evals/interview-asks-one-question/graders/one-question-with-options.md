---
type: llm
focus: last_message
weight: 2
---

Judge only what the reply asks the user to decide now.

PASS if all of these hold:
- The reply asks the user to decide one thing about partial refunds. A heading such as "Question 1" is fine, and so is a statement that more questions will follow later.
- The question offers at least two concrete options.
- The reply names one option as the recommendation.

FAIL if the reply asks the user to decide two or more separate things in the same message, offers no options, gives no recommendation, or writes a plan or code instead of a question.
