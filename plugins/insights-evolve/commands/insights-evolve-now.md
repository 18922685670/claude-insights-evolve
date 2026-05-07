---
description: Force-run the insights-evolve pipeline now (bypass the Stop counter).
---

Run the insights-evolve pipeline immediately, regardless of the current Stop counter.

Execute this Bash command and report what file it produced:

```bash
INSIGHTS_THRESHOLD=1 bash "${CLAUDE_PLUGIN_ROOT}/scripts/trigger.sh"
sleep 2
tail -20 "${INSIGHTS_HOME:-$HOME/.claude/insights-evolve}/log"
ls -1 "${INSIGHTS_HOME:-$HOME/.claude/insights-evolve}/public/" 2>/dev/null | tail -5
```

The pipeline runs in the background (the trigger script returns immediately).
A full round usually takes 5-15 minutes depending on /insights and the evolve step.
The final PDF lands in `~/.claude/insights-evolve/rounds/round-<timestamp>/` and is
copied to `~/.claude/insights-evolve/public/latest.pdf`.
