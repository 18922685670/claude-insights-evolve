#!/usr/bin/env bash
# Module 3 of 3: let a sandboxed headless claude evolve ~/.claude/skills/
# based on the summary from Module 2.
#
# Usage: 03-evolve-skills.sh <summary.md> <round_dir>
#
# Outputs (under round_dir):
#   03-skills-before-hash.txt  sha256 of every SKILL.md before
#   04-evolve-transcript.txt   full headless claude transcript
#   04-changes.md              evolver-authored change log (if produced)
#   05-skills-after-hash.txt   sha256 after
#   05-diff.txt                line diff of before vs after hashes
#
# Env:
#   INSIGHTS_LANG     en (default) | zh-CN
#   INSIGHTS_SKILLS_DIR  default $HOME/.claude/skills
#   INSIGHTS_EVOLVE_TIMEOUT  seconds, default 1200
#   INSIGHTS_EVOLVE_MAX_CHANGES  default 3
#   INSIGHTS_EVOLVE_PROMPT_FILE  override prompt entirely
#
# SAFETY: the prompt enforces a hard boundary — only SKILL.md files,
# inside ~/.claude/skills/, may be touched. No git, no settings.json,
# no business code. Treat the boundary as advisory; if you don't trust
# the model, set INSIGHTS_DISABLE_EVOLVE=1 and review summaries by hand.

set -e
SUMMARY_MD="$1"
ROUND_DIR="$2"
[ -z "$SUMMARY_MD" ] || [ -z "$ROUND_DIR" ] && { echo "usage: $0 <summary.md> <round_dir>" >&2; exit 2; }
[ -f "$SUMMARY_MD" ] || { echo "summary not found" >&2; exit 1; }

LANG_TAG="${INSIGHTS_LANG:-en}"
SKILLS_DIR="${INSIGHTS_SKILLS_DIR:-$HOME/.claude/skills}"
TIMEOUT_SEC="${INSIGHTS_EVOLVE_TIMEOUT:-1200}"
MAX_CHANGES="${INSIGHTS_EVOLVE_MAX_CHANGES:-3}"

mkdir -p "$ROUND_DIR" "$SKILLS_DIR"

# Snapshot
find "$SKILLS_DIR" -type f -name "SKILL.md" -exec sha256sum {} \; \
    | sort > "$ROUND_DIR/03-skills-before-hash.txt"

if [ -n "${INSIGHTS_EVOLVE_PROMPT_FILE:-}" ] && [ -f "$INSIGHTS_EVOLVE_PROMPT_FILE" ]; then
    PROMPT="$(cat "$INSIGHTS_EVOLVE_PROMPT_FILE")

----- previous round summary -----

$(cat "$SUMMARY_MD")"
elif [ "$LANG_TAG" = "zh-CN" ]; then
    PROMPT="你是 Claude Code 的自主进化模块。下方是上一周期的中文复盘摘要。基于摘要里「可以做成 skill 的新模式」「我没用上的现成功能」「下一步建议」三节，对 \`${SKILLS_DIR}/\` 做最多 ${MAX_CHANGES} 项具体改动。

【硬性边界】
- 只能动 \`${SKILLS_DIR}/*/SKILL.md\`、新增 \`${SKILLS_DIR}/<新名>/SKILL.md\`、或把不再用的 skill 整目录 mv 到 \`${SKILLS_DIR}/_disabled/\`。
- 禁止：动业务代码、git 操作、远程 SSH、改 settings.json、改 hooks、改 ~/.claude/bin/。
- 每个新 skill 必须有合格的 frontmatter（name + description 含触发关键词），description 要写清触发场景。
- 不要做需要业务代码改动的；只做能用 skill 文档表达的。

【交付】
- 完成后用 \`Write\` 在 \`${ROUND_DIR}/\` 下创建 \`04-changes.md\`，列每项改动：动了什么文件、为什么、用哪条摘要建议作为依据。
- 别在终端啰嗦，最后一段输出「DONE」。

【上一周期摘要】

$(cat "$SUMMARY_MD")"
else
    PROMPT="You are the self-evolution module for Claude Code. Below is the previous-round summary. Based on its 'Patterns that could become skills', 'Underused built-ins', and 'Next-step recommendations' sections, make at most ${MAX_CHANGES} concrete changes to \`${SKILLS_DIR}/\`.

[HARD BOUNDARIES]
- You may only edit \`${SKILLS_DIR}/*/SKILL.md\`, create new \`${SKILLS_DIR}/<name>/SKILL.md\`, or mv unused skill directories into \`${SKILLS_DIR}/_disabled/\`.
- Forbidden: business code, git, remote SSH, settings.json, hooks, ~/.claude/bin/.
- Every new SKILL.md must have valid frontmatter (name + description with trigger keywords). The description must clearly describe when the skill triggers.
- Do not propose changes that would need business-code modifications; only what can be expressed inside a SKILL.md (trigger description, checklist, command templates).

[DELIVERY]
- When done, use \`Write\` to create \`${ROUND_DIR}/04-changes.md\` listing each change: which file, why, which summary recommendation justifies it.
- Be brief in the terminal. End with the single word DONE on its own line.

[PREVIOUS ROUND SUMMARY]

$(cat "$SUMMARY_MD")"
fi

TRANSCRIPT="$ROUND_DIR/04-evolve-transcript.txt"
timeout "$TIMEOUT_SEC" claude -p "$PROMPT" --output-format text < /dev/null > "$TRANSCRIPT" || true

# Snapshot after + diff
find "$SKILLS_DIR" -type f -name "SKILL.md" -exec sha256sum {} \; \
    | sort > "$ROUND_DIR/05-skills-after-hash.txt"
diff "$ROUND_DIR/03-skills-before-hash.txt" "$ROUND_DIR/05-skills-after-hash.txt" \
    > "$ROUND_DIR/05-diff.txt" || true

CHANGED=$(wc -l < "$ROUND_DIR/05-diff.txt" | tr -d ' ')
echo "evolve done; changed lines: $CHANGED"
