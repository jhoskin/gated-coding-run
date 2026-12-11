---
description: Switch off the gate of this repository after a gated run is merged or abandoned.
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/disarm.sh")
---

# Disarm the gate

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/disarm.sh"`.
2. Show the output without changes. It holds the commands that delete the base tag.

Do not delete the tag yourself. CI needs it until the merge, and the owner decides when it goes.
