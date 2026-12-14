#!/bin/bash
# usage: claude2.sh [--gate "<cmd>"] <brief.md> [dir]   -- 2da cuenta Claude Code (subordinada), mismo CONTEXT.md/gate que team.sh
if [ ! -f "$HOME/.claude-sub/.credentials.json" ] && ! grep -q '"oauthAccount"' "$HOME/.claude-sub/.claude.json" 2>/dev/null; then
  echo "STOP: claude2 sin login (CLAUDE_CONFIG_DIR=~/.claude-sub, /login)"; exit 4
fi
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
BRIEF="$1"; DIR="${2:-$PWD}"; [ -f "$BRIEF" ] || { echo "usage: claude2.sh [--gate cmd] <brief.md> [dir]"; exit 2; }
T=$(basename "$BRIEF" .md)
MSG="$(cat "$BRIEF")"; [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO (no explores el repo)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/claude2.$T.$(date +%Y%m%d-%H%M%S).txt"
START=$(date +%s)
node "$TOOLS/office/say.js" claude2 task "$T" en_curso "START> role=claude2" >/dev/null 2>&1
cd "$DIR" && CLAUDE_CONFIG_DIR="$HOME/.claude-sub" claude -p --model "${CLAUDE2_MODEL:-sonnet}" --permission-mode acceptEdits --allowedTools "Bash Read Edit Write Grep Glob" <<< "$MSG" | tee "$LOG"; rc=${PIPESTATUS[0]}
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
DUR=$(( $(date +%s) - START ))
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" claude2 task "$T" hecha "DONE> role=claude2 ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" claude2 task "$T" pendiente "FALLO rc=$rc role=claude2, Claude revisa" >/dev/null 2>&1; fi
node "$TOOLS/office/say.js" claude2 status idle "libre" >/dev/null 2>&1
node "$TOOLS/office/quota.js" >/dev/null 2>&1
exit $rc
