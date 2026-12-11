# Decisions made without the owner

| ID | Decision | Reason |
| --- | --- | --- |
| RUN-01 | The result of `refund` has a `refund_id` key with the form `rf_<number>`. | The plan leaves other result keys open. A caller needs an identifier for each recorded refund. |
| RUN-02 | An unknown capture gives `CAPTURE_NOT_FOUND` before the amount check. | The plan does not state an order. The existing `refund_full` checks the capture first. |
