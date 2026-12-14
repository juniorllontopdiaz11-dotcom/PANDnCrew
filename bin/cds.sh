#!/bin/bash
# usage: cds.sh [--gate "<cmd>"] <brief.md> [dir]   -- 3er Claude Code (perfil ~/.claude-ds) con modelo DeepSeek API (Anthropic-compatible)
if [ -z "$DEEPSEEK_API_KEY" ]; then
  echo "STOP: cds sin DEEPSEEK_API_KEY"; exit 4
fi
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
BRIEF="$1"; DIR="${2:-$PWD}"; [ -f "$BRIEF" ] || { echo "usage: cds.sh [--gate cmd] <brief.md> [dir]"; exit 2; }
T=$(basename "$BRIEF" .md)
MSG="$(cat "$BRIEF")"; [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO (no explores el repo)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/cds.$T.$(date +%Y%m%d-%H%M%S).txt"
START=$(date +%s)
node "$TOOLS/office/say.js" cds task "$T" en_curso "START> role=cds" >/dev/null 2>&1
cd "$DIR" && ANTHROPIC_AUTH_TOKEN="$DEEPSEEK_API_KEY" CLAUDE_CONFIG_DIR="$HOME/.claude-ds" claude -p --model "${CDS_MODEL:-deepseek-v4-pro}" --permission-mode acceptEdits --allowedTools "Bash Read Edit Write Grep Glob" <<< "$MSG" | tee "$LOG"; rc=${PIPESTATUS[0]}
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
DUR=$(( $(date +%s) - START ))
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" cds task "$T" hecha "DONE> role=cds ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" cds task "$T" pendiente "FALLO rc=$rc role=cds, Claude revisa" >/dev/null 2>&1; fi
node "$TOOLS/office/say.js" cds status idle "libre" >/dev/null 2>&1
node "$TOOLS/office/quota.js" >/dev/null 2>&1
exit $rc
