#!/bin/bash
# usage: gemini.sh [--gate "<cmd>"] <brief.md> [dir]   -- one-shot Gemini (agy CLI, plan Gemini Plus), mismo CONTEXT.md/gate que team.sh
# ponytail: sin sesiones/--seguir/tope de gasto; si hace falta, mover a team.sh
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export PATH="$PATH:$HOME/.gemini/bin"
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
BRIEF="$1"; DIR="${2:-$PWD}"; [ -f "$BRIEF" ] || { echo "usage: gemini.sh [--gate cmd] <brief.md> [dir]"; exit 2; }
T=$(basename "$BRIEF" .md)
MSG="$(cat "$BRIEF")"; [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO (no explores el repo)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/gemini.$T.$(date +%Y%m%d-%H%M%S).txt"
START=$(date +%s)
node "$TOOLS/office/say.js" gemini task "$T" en_curso "START> role=gemini" >/dev/null 2>&1
cd "$DIR" && agy.exe -p "$MSG" --dangerously-skip-permissions --print-timeout 30m ${GEMINI_MODEL:+--model "$GEMINI_MODEL"} < /dev/null | tee "$LOG"; rc=${PIPESTATUS[0]}
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
DUR=$(( $(date +%s) - START ))
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" gemini task "$T" hecha "DONE> role=gemini ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" gemini task "$T" pendiente "FALLO rc=$rc role=gemini, Claude revisa" >/dev/null 2>&1; fi
node "$TOOLS/office/say.js" gemini status idle "libre" >/dev/null 2>&1
node "$TOOLS/office/quota.js" >/dev/null 2>&1
exit $rc
