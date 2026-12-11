---
type: regex
target: { source: file, path: .gated/checks.tsv }
pattern: '^REQ-001\t(fast|full)\t\S[\s\S]*^REQ-002\t(fast|full)\t\S'
flags: m
weight: 2
---
