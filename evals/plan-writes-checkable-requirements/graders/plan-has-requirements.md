---
type: regex
target: { source: file, path: docs/plans/refunds.md }
pattern: '^(?=[\s\S]*REQ-001)(?=[\s\S]*REQ-002)(?=[\s\S]*\bshall\b)(?=[\s\S]*DEC-01)(?=[\s\S]*INVALID_AMOUNT)'
weight: 2
---
