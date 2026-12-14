#!/bin/bash
# usage: cfree.sh [--gate "<cmd>"] <brief.md> [dir]   -- Claude Code (perfil ~/.claude-free) con OpenRouter modelos :free
CFREE_CHAIN="${CFREE_CHAIN:-nvidia/nemotron-3-ultra-550b-a55b:free meta/muse-ember-1.1:free recursive/flint-v1.1:free nvidia/nemotron-3.5-super-vl:free google/gemma-4-31b-it:free}"
if [ -z "$OPENROUTER_API_KEY" ]; then
  printf '%s\n' "STOP: cfree sin OPENROUTER_API_KEY"; exit 4
fi
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
BRIEF="$1"; DIR="${2:-$PWD}"; [ -f "$BRIEF" ] || { echo "usage: cfree.sh [--gate cmd] <brief.md> [dir]"; exit 2; }
T=$(basename "$BRIEF" .md)
MSG="$(cat "$BRIEF")"; [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO (no explores el repo)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
if [ ! -d "$HOME/.claude-free" ]; then mkdir -p "$HOME/.claude-free"; printf '{}' > "$HOME/.claude-free/settings.json"; fi
LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
LOG="$LOGDIR/cfree.$T.$(date +%Y%m%d-%H%M%S).txt"
START=$(date +%s)
node "$TOOLS/office/say.js" cfree task "$T" en_curso "START> role=cfree" >/dev/null 2>&1
read -ra _chain <<< "$CFREE_CHAIN"; rc=1
for ((i=0; i<${#_chain[@]}; i++)); do
  M="${_chain[$i]}"
  cd "$DIR" && ANTHROPIC_BASE_URL=https://openrouter.ai/api ANTHROPIC_AUTH_TOKEN="$OPENROUTER_API_KEY" ANTHROPIC_API_KEY="" CLAUDE_CONFIG_DIR="$HOME/.claude-free" ANTHROPIC_DEFAULT_HAIKU_MODEL="$M" ANTHROPIC_SMALL_FAST_MODEL="$M" claude -p --model "$M" --permission-mode acceptEdits --allowedTools "Bash Read Edit Write Grep Glob" <<< "$MSG" | tee "$LOG"; rc=${PIPESTATUS[0]}
  [ $rc -eq 0 ] && break
  if grep -qiE '429|rate.?limit|quota|unavailable|exhausted|insufficient|credits' "$LOG"; then
    if [ $((i+1)) -ge ${#_chain[@]} ]; then echo "ESCALATE: CFREE_CHAIN agotada"; rc=3; fi
    continue
  fi
  break
done
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
DUR=$(( $(date +%s) - START ))
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" cfree task "$T" hecha "DONE> role=cfree ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" cfree task "$T" pendiente "FALLO rc=$rc role=cfree, Claude revisa" >/dev/null 2>&1; fi
node "$TOOLS/office/say.js" cfree status idle "libre" >/dev/null 2>&1
node "$TOOLS/office/quota.js" >/dev/null 2>&1
exit $rc
