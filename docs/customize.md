# Customize

All configuration is via env vars — no code edits required for normal use. Set them in `~/.bashrc` / `~/.zshrc`, or in a wrapper script around `trigger.sh`.

## Env reference

| Variable | Default | Effect |
|---|---|---|
| `INSIGHTS_HOME` | `~/.claude/insights-evolve` | Where state, logs, and round archives live |
| `INSIGHTS_THRESHOLD` | `50` | Number of Stop events between fires |
| `INSIGHTS_LANG` | `en` | Prompt language for analyze + evolve. Currently `en` or `zh-CN`. |
| `INSIGHTS_DISABLE_EVOLVE` | `0` | If `1`, skip the skill-mutation step. Pipeline still produces the analyze PDF. |
| `INSIGHTS_NOTIFY` | `<plugin>/scripts/notify.sh` | Path to the notifier script invoked with the final PDF |
| `INSIGHTS_SKILLS_DIR` | `~/.claude/skills` | What the evolve step is allowed to mutate |
| `INSIGHTS_USAGE_REPORT` | `~/.claude/usage-data/report.html` | Where Anthropic's `/insights` writes its HTML output |
| `INSIGHTS_RUN_TIMEOUT` | `600` | Seconds for `/insights` itself |
| `INSIGHTS_ANALYZE_TIMEOUT` | `600` | Seconds for the analyze step |
| `INSIGHTS_EVOLVE_TIMEOUT` | `1200` | Seconds for the evolve step (it does real edits, so longer) |
| `INSIGHTS_EVOLVE_MAX_CHANGES` | `3` | Upper bound the prompt asks the evolver to respect |
| `INSIGHTS_ANALYZE_PROMPT_FILE` | *(unset)* | Override the entire analyze prompt with this file's contents |
| `INSIGHTS_EVOLVE_PROMPT_FILE` | *(unset)* | Override the entire evolve prompt |

## Override the analyze prompt

The default prompt asks for a 4-5 section structured summary in the language picked by `INSIGHTS_LANG`. If you want something different (e.g. a single executive paragraph, a Notion-friendly format, citations only), point at your own:

```bash
mkdir -p ~/.config/insights-evolve
cat > ~/.config/insights-evolve/analyze-prompt.txt <<'EOF'
You are a senior staff engineer reviewing my AI tooling usage.
Below is a Claude Code /insights report. Write a brutal one-page review:
- 3 bullets: what I did well
- 5 bullets: what I'm doing wrong (with specific tool/skill names)
- 3 bullets: experiments to try next week
Output markdown. No filler. End with a 1-line "north star" recommendation.

----- /insights report -----

EOF
export INSIGHTS_ANALYZE_PROMPT_FILE=~/.config/insights-evolve/analyze-prompt.txt
```

The script appends the plaintext-ified report to whatever you put in the file. So end your prompt with a header like `----- /insights report -----` so the model knows where the report begins.

## Override the evolve prompt

Same pattern. The default prompt enforces a hard boundary (only `~/.claude/skills/*/SKILL.md`, no business code, no git, no settings). If you write your own, **keep that boundary** unless you intentionally want the model to do more.

```bash
cat > ~/.config/insights-evolve/evolve-prompt.txt <<'EOF'
You are reviewing my skill library. Only edit ~/.claude/skills/*/SKILL.md.
For each change, EXPLAIN before editing. Make at most 1 change per round.
When done, write a Write call creating <ROUND_DIR>/04-changes.md.
End with the single word DONE.

----- previous summary -----

EOF
export INSIGHTS_EVOLVE_PROMPT_FILE=~/.config/insights-evolve/evolve-prompt.txt
```

## Read-only mode (no skill edits)

If you don't want any auto-mutation:

```bash
export INSIGHTS_DISABLE_EVOLVE=1
```

The PDF still gets produced — it just won't include a "what I changed" section. This is the safest mode while you're getting comfortable with the prompt.

## Replace the notifier

The notifier is a single script that takes `(pdf_path, round_dir, round_n)`. Examples in `examples/`:

- `notify-feishu.sh`
- `notify-slack.sh`
- `notify-discord.sh`
- `notify-email.sh`

To use one:

```bash
export INSIGHTS_NOTIFY=$HOME/claude-insights-evolve/examples/notify-feishu.sh
```

To write your own — say, a Webex / Teams / Telegram / Pushover / SSE client — just follow the same calling convention. The default `notify.sh` always writes to `~/.claude/insights-evolve/public/latest.pdf` first, so you can be lazy: read latest.pdf instead of routing it.

## Scope: what NOT to customize via this plugin

This plugin deliberately does **not** offer:

- Auto-commit / auto-push of skill changes (do that yourself if you want; the round archive has the diff)
- Calling external models (Claude API, OpenAI) — uses the local `claude` CLI on purpose
- Cross-machine sync (state is per-machine; sync `~/.claude/insights-evolve/rounds/` yourself if needed)

If you need those, fork. PRs that keep the plugin small are welcome.
