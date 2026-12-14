#!/bin/bash
# usage: hermes.sh [--gate "<cmd>"] <brief.md> [dir]   -- one-shot Hermes Agent (gratis: HERMES_PROVIDER/HERMES_MODEL), same CONTEXT.md/gate idea as team.sh
# ponytail: sin sesiones/--seguir/tope de gasto; si hace falta, mover a team.sh
export PATH="$PATH:$HOME/AppData/Local/hermes/bin"
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# modelo :free de model_catalog.json:193 (catalogo filtra por tool-calling)
HP="${HERMES_PROVIDER:-openrouter}"; HM="${HERMES_MODEL:-nvidia/nemotron-3-ultra-550b-a55b:free}"
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
BRIEF="$1"; DIR="${2:-$PWD}"; [ -f "$BRIEF" ] || { echo "usage: hermes.sh [--gate cmd] <brief.md> [dir]"; exit 2; }
MSG="$(cat "$BRIEF")"; [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO (no explores el repo)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/hermes.$(basename "$BRIEF" .md).$(date +%Y%m%d-%H%M%S).txt"
T="hermes.$(basename "$BRIEF" .md)"; START=$(date +%s)
node "$TOOLS/office/say.js" hermes task "$T" en_curso "START> role=hermes model=$HM" >/dev/null 2>&1
cd "$DIR" && hermes --provider "$HP" -m "$HM" -z "$MSG" < /dev/null | tee "$LOG"; rc=${PIPESTATUS[0]}
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
DUR=$(( $(date +%s) - START ))
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" hermes task "$T" hecha "DONE> role=hermes ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" hermes task "$T" pendiente "FALLO rc=$rc role=hermes, Claude revisa" >/dev/null 2>&1; fi
node "$TOOLS/office/say.js" hermes status idle "libre" >/dev/null 2>&1
exit $rc
