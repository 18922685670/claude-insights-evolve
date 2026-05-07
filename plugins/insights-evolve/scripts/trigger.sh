#!/usr/bin/env bash
# insights-evolve: orchestrator for the Stop-hook trigger.
# - Counts Stop events
# - Every $INSIGHTS_THRESHOLD (default 50), runs the 3-stage pipeline
# - All errors swallowed: a Stop hook MUST NOT fail or Claude Code disables it
#
# Calls (in order):
#   scripts/01-run-insights.sh <round_dir>
#   scripts/02-analyze.sh <report.html> <summary.md>
#   scripts/03-evolve-skills.sh <summary.md> <round_dir>
#   scripts/04-render-pdf.py <final.md> <pdf_path> <title>
#   scripts/notify.sh <pdf_path> <round_dir> <round_n>

set +e
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# ------ config (override via env) ------
INSIGHTS_HOME="${INSIGHTS_HOME:-$HOME/.claude/insights-evolve}"
INSIGHTS_THRESHOLD="${INSIGHTS_THRESHOLD:-50}"
INSIGHTS_LANG="${INSIGHTS_LANG:-en}"               # en | zh-CN
INSIGHTS_DISABLE_EVOLVE="${INSIGHTS_DISABLE_EVOLVE:-0}"
INSIGHTS_NOTIFY="${INSIGHTS_NOTIFY:-$SCRIPT_DIR/notify.sh}"
export INSIGHTS_HOME INSIGHTS_LANG INSIGHTS_DISABLE_EVOLVE

mkdir -p "$INSIGHTS_HOME"/{rounds,public}
COUNTER="$INSIGHTS_HOME/counter"
LOCK="$INSIGHTS_HOME/running.lock"
LOG="$INSIGHTS_HOME/log"
RUNS_LOG="$INSIGHTS_HOME/runs.jsonl"

exec 2>>"$INSIGHTS_HOME/log.stderr" || true
[ -f "$COUNTER" ] || echo 0 > "$COUNTER"

# Recursion guard: when our internal headless claude calls finish they
# also fire Stop -> this script. Skip if we're already inside a pipeline.
[ -n "${INSIGHTS_TRIGGER_ACTIVE:-}" ] && exit 0

n=$(cat "$COUNTER" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$COUNTER"
echo "[$(date -Iseconds)] session end, counter=$n/$INSIGHTS_THRESHOLD" >> "$LOG"
[ "$n" -lt "$INSIGHTS_THRESHOLD" ] && exit 0

if [ -f "$LOCK" ]; then
    echo "[$(date -Iseconds)] another run in progress, skip" >> "$LOG"
    exit 0
fi
touch "$LOCK"
echo 0 > "$COUNTER"

(
    trap 'rm -f "$LOCK"' EXIT
    export INSIGHTS_TRIGGER_ACTIVE=1

    STAMP=$(date +%Y%m%d-%H%M%S)
    ROUND_DIR="$INSIGHTS_HOME/rounds/round-$STAMP"
    mkdir -p "$ROUND_DIR"
    STAGE_LOG="$ROUND_DIR/stage.log"
    export ROUND_STAMP="$STAMP"

    log_stage() { echo "[$(date -Iseconds)] [$1] $2" | tee -a "$STAGE_LOG" >> "$LOG"; }

    write_run_record() {
        python3 - "$@" <<'PY' >> "$RUNS_LOG"
import json, sys, os, datetime
status, err_stage, pdf_path, skills_changed = sys.argv[1:5]
print(json.dumps({
    "ts": datetime.datetime.now().isoformat(timespec='seconds'),
    "round": os.environ.get("ROUND_STAMP", ""),
    "status": status,
    "error_stage": err_stage or None,
    "pdf_path": pdf_path or None,
    "skills_changed": int(skills_changed) if skills_changed.isdigit() else 0,
}, ensure_ascii=False))
PY
    }

    # ------ Stage 1: /insights ------
    log_stage S1 "running /insights"
    REPORT="$ROUND_DIR/01-report.html"
    if ! bash "$SCRIPT_DIR/01-run-insights.sh" "$REPORT" >> "$STAGE_LOG" 2>&1; then
        log_stage S1 "FAILED"
        write_run_record "failed" "insights_run" "" "0"
        exit 0
    fi
    log_stage S1 "report saved -> $REPORT"

    # ------ Stage 2: analyze ------
    log_stage S2 "analyzing report"
    SUMMARY_MD="$ROUND_DIR/02-summary.md"
    if ! bash "$SCRIPT_DIR/02-analyze.sh" "$REPORT" "$SUMMARY_MD" >> "$STAGE_LOG" 2>&1; then
        log_stage S2 "FAILED"
        write_run_record "failed" "analyze" "" "0"
        exit 0
    fi
    log_stage S2 "summary size=$(wc -c < "$SUMMARY_MD") bytes"

    # ------ Stage 3: evolve skills ------
    SKILLS_CHANGED=0
    if [ "$INSIGHTS_DISABLE_EVOLVE" = "1" ]; then
        log_stage S3 "evolve disabled by INSIGHTS_DISABLE_EVOLVE=1"
    else
        log_stage S3 "evolving ~/.claude/skills/"
        if ! bash "$SCRIPT_DIR/03-evolve-skills.sh" "$SUMMARY_MD" "$ROUND_DIR" >> "$STAGE_LOG" 2>&1; then
            log_stage S3 "evolve had errors (continuing — report still produced)"
        fi
        if [ -f "$ROUND_DIR/05-diff.txt" ]; then
            SKILLS_CHANGED=$(wc -l < "$ROUND_DIR/05-diff.txt" | tr -d ' ')
        fi
        log_stage S3 "skills changed lines: $SKILLS_CHANGED"
    fi

    # ------ Stage 4: merge into final markdown ------
    SEQ_N=$(grep -c '"status": "ok"\|"status": "partial"' "$RUNS_LOG" 2>/dev/null || echo 0)
    SEQ_N=$((SEQ_N + 1))
    YYMMDD=$(date +%y%m%d)

    if [ "$INSIGHTS_LANG" = "zh-CN" ]; then
        TITLE="${YYMMDD} 第 ${SEQ_N} 次见解报告"
        H_SUMMARY="一、报告解读"
        H_CHANGES="二、本次自主进化"
        H_OUTLINE="改动概要"
        H_DETAIL="详细改动说明"
        H_FOOT="三、复盘归档"
        L_GENAT="生成时间"
        L_TRIG="触发时机"
        L_THR_SUF="次会话结束"
        L_CHANGED="skills 文件变更行数"
        L_ARCHIVE="本轮档案"
        L_HISTORY="累计运行历史"
        L_NOCHANGES="（未生成 04-changes.md，下方为执行输出末尾）"
    else
        TITLE="Insights Report #${SEQ_N} (${YYMMDD})"
        H_SUMMARY="1. Summary of /insights"
        H_CHANGES="2. Self-evolution this round"
        H_OUTLINE="Overview"
        H_DETAIL="Change details"
        H_FOOT="3. Archive"
        L_GENAT="Generated"
        L_TRIG="Trigger"
        L_THR_SUF="Stop events"
        L_CHANGED="Skills lines changed"
        L_ARCHIVE="Round archive"
        L_HISTORY="Run history"
        L_NOCHANGES="_(no 04-changes.md produced; tail of evolve transcript below)_"
    fi

    PDF_NAME="${YYMMDD}-insights-${SEQ_N}.pdf"
    [ "$INSIGHTS_LANG" = "zh-CN" ] && PDF_NAME="${YYMMDD}-第${SEQ_N}次见解报告.pdf"
    FINAL_MD="$ROUND_DIR/06-final-report.md"
    FINAL_PDF="$ROUND_DIR/${PDF_NAME}"

    {
        echo "# ${TITLE}"
        echo
        echo "**${L_GENAT}**: $(date '+%Y-%m-%d %H:%M:%S')   **${L_TRIG}**: ${INSIGHTS_THRESHOLD} ${L_THR_SUF}"
        echo
        echo "---"; echo
        echo "# ${H_SUMMARY}"; echo
        cat "$SUMMARY_MD"
        echo; echo "---"; echo
        echo "# ${H_CHANGES}"; echo
        echo "## ${H_OUTLINE}"; echo
        echo "- ${L_CHANGED}: ${SKILLS_CHANGED}"
        echo
        echo "## ${H_DETAIL}"; echo
        if [ -f "$ROUND_DIR/04-changes.md" ]; then
            cat "$ROUND_DIR/04-changes.md"
        else
            echo "${L_NOCHANGES}"; echo
            tail -60 "$ROUND_DIR/04-evolve-transcript.txt" 2>/dev/null
        fi
        echo; echo "---"; echo
        echo "# ${H_FOOT}"; echo
        echo "- ${L_ARCHIVE}: \`${ROUND_DIR}/\`"
        echo "- ${L_HISTORY}: \`${RUNS_LOG}\`"
    } > "$FINAL_MD"

    # ------ Stage 5: render PDF ------
    log_stage S5 "rendering PDF"
    if ! python3 "$SCRIPT_DIR/04-render-pdf.py" "$FINAL_MD" "$FINAL_PDF" "$TITLE" >> "$STAGE_LOG" 2>&1; then
        log_stage S5 "PDF render failed; notifying with markdown fallback"
        FINAL_PDF="$FINAL_MD"
        NOTIFY_STATUS="partial"
    else
        log_stage S5 "PDF -> $FINAL_PDF"
        NOTIFY_STATUS="ok"
    fi
    cp -f "$FINAL_PDF" "$INSIGHTS_HOME/public/$(basename "$FINAL_PDF")" 2>/dev/null

    # ------ Stage 6: notify ------
    log_stage S6 "calling notifier: $INSIGHTS_NOTIFY"
    bash "$INSIGHTS_NOTIFY" "$FINAL_PDF" "$ROUND_DIR" "$SEQ_N" >> "$STAGE_LOG" 2>&1 \
        && log_stage S6 "notifier OK" \
        || log_stage S6 "notifier FAILED (report still saved locally)"

    write_run_record "$NOTIFY_STATUS" "" "$FINAL_PDF" "$SKILLS_CHANGED"
    log_stage DONE "round complete · pdf=$(basename "$FINAL_PDF")"
) &

disown
exit 0
