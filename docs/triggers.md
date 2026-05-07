# Trigger modes

## 1. Stop counter (default)

Fires every `INSIGHTS_THRESHOLD` (default 50) Claude Code session ends.

This is wired automatically by the plugin's `hooks/hooks.json`:

```json
{
  "hooks": {
    "Stop": [
      { "matcher": "",
        "hooks": [{ "type": "command",
                    "command": "bash \"${CLAUDE_PLUGIN_ROOT}/scripts/trigger.sh\"" }] }
    ]
  }
}
```

The trigger script counts in `~/.claude/insights-evolve/counter` and only kicks off the pipeline when the counter reaches the threshold.

**Tune it** by exporting in your shell rc (`.bashrc` / `.zshrc`):

```bash
export INSIGHTS_THRESHOLD=20    # every 20 sessions
export INSIGHTS_THRESHOLD=100   # every 100
export INSIGHTS_THRESHOLD=10    # aggressive — for testing
```

The hook reads the env var fresh each Stop, so changes take effect on next session.

**Why count Stop events instead of using a real timer?** Claude Code only runs the hook scripts when something happens in the editor. Counting Stop is the cheapest "every N sessions" approximation that doesn't need any background daemon.

---

## 2. Cron (time-based)

If you want fixed cadence ("every Sunday at 9pm", "first of every month"), bypass the Stop counter and fire the trigger directly from cron.

```bash
crontab -e
```

Add one of:

```cron
# every Sunday 21:00
0 21 * * 0  INSIGHTS_THRESHOLD=1 bash $HOME/claude-insights-evolve/plugins/insights-evolve/scripts/trigger.sh

# 1st of each month, 09:30
30 9 1 * *  INSIGHTS_THRESHOLD=1 bash $HOME/claude-insights-evolve/plugins/insights-evolve/scripts/trigger.sh

# nightly at 03:00
0 3 * * *   INSIGHTS_THRESHOLD=1 bash $HOME/claude-insights-evolve/plugins/insights-evolve/scripts/trigger.sh
```

`INSIGHTS_THRESHOLD=1` forces the pipeline to fire on this single invocation regardless of the counter (the counter is incremented and reset internally, so cron-mode and Stop-counter mode can coexist if you want both).

You can disable the Stop hook entirely by removing the plugin (`/plugin uninstall insights-evolve@insights-evolve`) and keeping only cron — the scripts work standalone.

---

## 3. Manual

When you want a report **right now** without waiting:

### From inside Claude Code

```
/insights-evolve-now
```

The slash command shells out to the trigger.

### From a terminal

```bash
INSIGHTS_THRESHOLD=1 bash ~/claude-insights-evolve/plugins/insights-evolve/scripts/trigger.sh
```

### Watch progress

The pipeline runs in the background (the trigger returns immediately so it never blocks Claude's Stop event). Watch the live log:

```bash
tail -f ~/.claude/insights-evolve/log
# or full per-round detail:
tail -f ~/.claude/insights-evolve/rounds/round-*/stage.log
```

A round usually takes **5-15 minutes** depending on `/insights` latency and how much the evolve step writes. Output ends up in `~/.claude/insights-evolve/public/latest.pdf` plus the round archive.

---

## Concurrency

Only one pipeline runs at a time. The trigger writes `~/.claude/insights-evolve/running.lock` and refuses to start a second instance — useful if Stop counter and cron happen to coincide.

If a previous run crashed and left the lock, delete it:

```bash
rm ~/.claude/insights-evolve/running.lock
```

(The trigger's exit-trap normally cleans this up.)
