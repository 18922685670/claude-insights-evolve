# claude-insights-evolve

Self-improving Claude Code loop. Every N sessions, it:

1. **Runs `/insights`** — Anthropic's built-in usage analytics report.
2. **Analyzes** the report with a headless `claude -p` into a structured "report-of-the-report".
3. **Evolves** your `~/.claude/skills/` library: a sandboxed `claude -p` reads the analysis and proposes up to N concrete edits to your SKILL.md files.

The three steps are merged into one PDF, then handed to a pluggable notifier (local file by default; example notifiers for Feishu, Slack, Discord, email).

> No new dependencies on Claude Code beyond what `/insights` already needs. No telemetry. Everything runs locally; the headless `claude` calls use your existing CLI session.

---

## Why

Skills accumulate without feedback. Without seeing what you actually do across sessions, your skill library drifts: dead skills stay around, new patterns never get captured. `/insights` already knows this — it just doesn't write it down.

This plugin closes the loop:

```
50 sessions → /insights → "what changed?" → mutate skills → next 50 sessions
```

---

## Install

### 1. Clone

```bash
git clone https://github.com/<you>/claude-insights-evolve ~/claude-insights-evolve
```

### 2. Add the marketplace + plugin to Claude Code

In Claude Code:

```
/plugin marketplace add ~/claude-insights-evolve
/plugin install insights-evolve@insights-evolve
```

### 3. Install Python deps for PDF rendering

```bash
pip install --user playwright
python3 -m playwright install chromium
```

(Skip if you don't need PDFs — set `INSIGHTS_DISABLE_EVOLVE=0` and the markdown report still gets delivered.)

### 4. (Optional) Install Chinese fonts for non-Latin reports

```bash
# Debian/Ubuntu
sudo apt install fonts-noto-cjk
# macOS
# Already has CJK fonts.
```

### 5. Verify

```bash
~/claude-insights-evolve/plugins/insights-evolve/scripts/health.sh
```

### 6. Force a test round

```bash
INSIGHTS_THRESHOLD=1 bash ~/claude-insights-evolve/plugins/insights-evolve/scripts/trigger.sh
# wait 5-15 minutes
ls ~/.claude/insights-evolve/public/
```

---

## How it triggers

Three modes — pick one. See [docs/triggers.md](docs/triggers.md) for details.

| Mode | When it fires | Setup |
|------|---------------|-------|
| **Stop counter** *(default)* | Every N Claude Code sessions end | Already wired by the plugin's `Stop` hook |
| **Cron** | Time-based (e.g. nightly, weekly) | One crontab line |
| **Manual** | On demand | `/insights-evolve-now` slash command, or `bash trigger.sh` |

Override the threshold:

```bash
# In ~/.bashrc or ~/.zshrc — applies to every Claude Code session
export INSIGHTS_THRESHOLD=20      # default: 50
```

---

## How it delivers

The default notifier saves the PDF to `~/.claude/insights-evolve/public/latest.pdf` and emits a desktop notification.

To deliver elsewhere:

```bash
export INSIGHTS_NOTIFY=$HOME/claude-insights-evolve/examples/notify-feishu.sh
# also: notify-slack.sh, notify-discord.sh, notify-email.sh
```

Each example notifier is ~30 lines and self-documents its required env. Write your own using the same contract:

```
notifier $1=PDF_PATH  $2=ROUND_DIR  $3=ROUND_NUMBER
```

---

## What gets touched

**The plugin only touches:**

- `~/.claude/insights-evolve/` (state, logs, archives, PDFs)
- `~/.claude/skills/*/SKILL.md` (the evolve step, with hard-coded prompt boundary)
- `~/.claude/usage-data/report.html` (read by `/insights`, not written by us)

**The plugin never touches:** your project code, git, settings.json, hooks, or anything outside `~/.claude/`. The evolve prompt enforces this as a hard boundary; if you don't trust it, set `INSIGHTS_DISABLE_EVOLVE=1` and review summaries by hand.

---

## Architecture

```
hooks/hooks.json
    └─ Stop event → scripts/trigger.sh (counter + lock + recursion guard)
                       │
                       ├─ scripts/01-run-insights.sh   ← runs /insights, captures report.html
                       ├─ scripts/02-analyze.sh        ← headless claude → markdown summary
                       ├─ scripts/03-evolve-skills.sh  ← sandboxed claude → mutate SKILL.md
                       ├─ scripts/04-render-pdf.py    ← markdown → PDF
                       └─ scripts/notify.sh           ← user-overridable delivery hook
```

Each module has a clean stdin/stdout contract — you can call them individually for testing or build a different orchestrator on top.

---

## Customize

See [docs/customize.md](docs/customize.md):

- Change the analyze prompt (different summary style, different language)
- Change the evolve prompt (different boundary, different guidance)
- Change the threshold, the lang, the skill dir
- Replace the notifier
- Skip the evolve step entirely (read-only mode)

---

## State layout

```
~/.claude/insights-evolve/
├── counter                       # 0..N
├── running.lock                  # presence = pipeline currently active
├── log                           # main log
├── log.stderr                    # hook stderr (kept separate)
├── runs.jsonl                    # one JSON line per round
├── public/
│   └── latest.pdf                # symlinkable, always-current report
└── rounds/
    └── round-20260508-031245/
        ├── 01-report.html        # raw /insights output
        ├── 02-summary.md         # analyze step
        ├── 03-skills-before-hash.txt
        ├── 04-evolve-transcript.txt
        ├── 04-changes.md         # evolve step's authored change log
        ├── 05-skills-after-hash.txt
        ├── 05-diff.txt
        ├── 06-final-report.md
        ├── YYMMDD-insights-N.pdf
        └── stage.log
```

Per-round archives let you audit what the evolve step did, and roll back individual SKILL.md changes from the before-hash snapshots.

---

## Roadmap / not done

- Built-in rollback command (`insights-evolve revert <round>`).
- Optional review gate (mark proposed edits as `.proposed` and let user accept/reject).
- Per-skill cooldown (don't keep editing the same SKILL.md every round).
- Webhook notifier example (generic JSON POST).

PRs welcome.

---

## License

MIT — see [LICENSE](LICENSE).
