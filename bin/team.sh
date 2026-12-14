#!/bin/bash
# ponytail: one router; role = OpenCode agent in ~/.config/opencode/agent/*.md (persona there), model forced here with -m.
# Shared rules: ~/.config/opencode/AGENTS.md. Backup of the 18-nov version: team.sh.pre-1119. Design: briefs/team_design_1119.md
# DeepSeek direct API key: env DEEPSEEK_API_KEY (read by OpenCode's built-in "deepseek" provider). Never echo it.
usage() { cat <<'U'
usage: team.sh <role> [--gate "<cmd>"] [--retries N] [--seguir <tarea>] <brief.md> [dir]
roles:
  code     programador  opencode-go/deepseek-v4.1-flash (suscripcion Go) -- default, tareas acotadas
  codeapi  programador  deepseek/deepseek-flash (API directa pagada)    -- solo explicito / si Go da cuota agotada
  multi    programador  opencode-go/glm-5.3                     -- diff de varios archivos (alias: code2; glm-5.2 retirado 19-nov)
  pro      programador  deepseek/deepseek-v4-pro (API directa pagada)   -- escalado si Flash/GLM-5.2 fallan
  proapi   programador  deepseek/deepseek-v4-pro (API directa pagada)   -- solo explicito / si Go da cuota agotada
  glm53    programador  opencode-go/glm-5.3                     -- solo explicito
  kimi3    disenador    opencode-go/kimi-k3                     -- solo explicito
  kimi31   programador  opencode-go/kimi-k3.1-pro               -- solo explicito, tareas dificiles
  grok   programador  opencode-go/grok-4.7 -- solo explicito (cuota Go, vuelve 18-dic)
  groki  investigador  opencode-go/grok-4.7 -- solo explicito
  minimax   programador  opencode-go/minimax-m4 -- 1M contexto, logs/disasm largos (cuota Go)
  minimaxi  investigador  opencode-go/minimax-m4 -- solo explicito
  review   revisor      opencode-go/glm-5.3
  fast     rapido       opencode-go/glm-5.3-flash
  design   disenador    opencode-go/glm-5.3
  ds       investigador (modelo del agente: opencode-go/deepseek-v4.1-flash)
  free     investigador opencode/deepseek-v4.1-flash-free (Zen, gratis)
  ember    programador  opencode/muse-ember-1.1-free (Zen, gratis hasta 15-dic)
  emberi   investigador opencode/muse-ember-1.1-free (Zen, gratis)
  mimo/nemo/seag/savant/hy4/flint/iceman programador opencode/*-free (Zen, gratis) | nemol rapido | libre programador (cae al siguiente gratis si cuota)
  local    local        Qwen3.5-4B llama.cpp
  hermes   Hermes Agent (Nous) deepseek-v4-pro, one-shot -- ver $AIKIT_HOME/bin/hermes.sh
  gemini   Google AI Pro (agy, tu cuenta) gemini-4-carbon-high -- ver $AIKIT_HOME/bin/gemini.sh
  gpro     programador fuerte (Google AI Pro) gemini-4-hydrogen-xhigh -- escalado
  gneon    segunda opinion / revisor (Google AI Pro) gemini-4-neon-xhigh
  claude2  codigo dificil, 2da cuenta Claude Code (subordinada)
  cds  Claude Code + DeepSeek API (skills/plugins completos)
  cfree Claude Code + OpenRouter modelos :free (skills/plugins completos)
  gorch    tareas largas multi-paso (Google AI Pro) gemini-pro-orchestrator
  nvk nvmm nvglm programador nvidia/* (NVIDIA NIM, env NVIDIA_API_KEY)
  list     lista agentes
--gate "<cmd>": al terminar el agente corre <cmd> (bash -c, en <dir>). Si rc!=0 devuelve las
  ultimas 60 lineas a la MISMA sesion, max --retries (1) reintento; luego imprime ESCALATE.
--seguir <tarea>: continua la sesion de una tarea anterior (el bot ya tiene lo que leyo; brief = solo la orden nueva).
<dir>/CONTEXT.md: si existe, va al INICIO del primer mensaje (prefijo fijo = cache barata; el bot no explora el repo).
env: DS_CAP_USD (default 1.50/dia, solo roles deepseek/* directos; al tope cae a 'gemini'),
     TEAM_NO_PEAK_WARN=1 (silencia aviso de hora pico)
exit: 0 ok | 2 uso | 3 gate fallo tras reintentos (ESCALATE) | otro = rc de opencode
plantillas: $AIKIT_HOME/briefs/templates/{code,review,investigate,translate}.md
gasto: $AIKIT_HOME/deepseek_spend.tsv  traza: $AIKIT_HOME/briefs/trace.jsonl  logs: $AIKIT_HOME/briefs/runs/
U
}
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"; LIB="$TOOLS/bin/team_lib.js"; SPEND="$TOOLS/deepseek_spend.tsv"; TRACE="$TOOLS/briefs/trace.jsonl"
CAP="${DS_CAP_USD:-0.50}"; GATE=""; RETRIES=1
case "$1" in -h|--help|help) usage; exit 0 ;; "") usage; exit 2 ;; esac
ROLE="$1"; shift; POS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --gate) GATE="$2"; shift 2 ;;
    --retries) RETRIES="$2"; shift 2 ;;
    --seguir) PREV="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) POS+=("$1"); shift ;;
  esac
done
BRIEF="${POS[0]}"; DIR="${POS[1]:-$PWD}"; M=""
LIBRE=0
FREE_CHAIN="${FREE_CHAIN:-opencode/muse-ember-1.1-free opencode/deepseek-v4.1-flash-free opencode/mimo-v2.6-flash-free opencode/nemotron-3.5-super-vl-free opencode/seaglass-alpha-free opencode/subq-savant-1.4-free opencode/hy4-flash-free opencode/flint-v1.1-free opencode/iceman-free}"
case "$ROLE" in
  code)        A=programador; M=opencode-go/deepseek-v4.1-flash ;;
  multi|code2) A=programador; M=opencode-go/glm-5.3 ;;
  pro)         A=programador; M=deepseek/deepseek-v4-pro ;;  # API directa pagada, mismo que proapi
  codeapi)     A=programador; M=deepseek/deepseek-flash ;;       # API directa pagada, solo explicito / si Go da cuota agotada
  proapi)      A=programador; M=deepseek/deepseek-v4-pro ;;      # API directa pagada, solo explicito / si Go da cuota agotada
  glm53)       A=programador; M=opencode-go/glm-5.3 ;;
  kimi3)       A=disenador;   M=opencode-go/kimi-k3 ;;
  kimi31)      A=programador; M=opencode-go/kimi-k3.1-pro ;;   # solo explicito, tareas dificiles
  grok)  A=programador;  M=opencode-go/grok-4.7 ;;
  groki) A=investigador; M=opencode-go/grok-4.7 ;;
  minimax)  A=programador;  M=opencode-go/minimax-m4 ;;
  minimaxi) A=investigador; M=opencode-go/minimax-m4 ;;
  fast)        A=rapido ;;
  review)      A=revisor; M=opencode-go/glm-5.3 ;;
  design)      A=disenador;   M=opencode-go/glm-5.3 ;;
  ds)          A=investigador ;;
  free)        A=investigador; M=opencode/deepseek-v4.1-flash-free ;;
  ember)       A=programador; M=opencode/muse-ember-1.1-free ;;
  emberi)      A=investigador; M=opencode/muse-ember-1.1-free ;;
  # GRATIS por tier: A=ember free mimo nemo | B=seag savant hy4 | C=flint iceman nemol
  mimo)        A=programador; M=opencode/mimo-v2.6-flash-free ;;
  nemo)        A=programador; M=opencode/nemotron-3.5-super-vl-free ;;
  seag)        A=programador; M=opencode/seaglass-alpha-free ;;
  savant)      A=programador; M=opencode/subq-savant-1.4-free ;;
  hy4)         A=programador; M=opencode/hy4-flash-free ;;
  flint)       A=programador; M=opencode/flint-v1.1-free ;;
  iceman)      A=programador; M=opencode/iceman-free ;;
  nemol)       A=rapido; M=opencode/nemotron-3.5-lightning-free ;;
  nemou)       A=rapido; M=openrouter/nvidia/nemotron-3-ultra-550b-a55b:free ;;
  gapi)        A=programador; M=google/gemini-4-hydrogen ;;
  nvk)         A=programador; M=nvidia/moonshotai/kimi-k3.1-pro ;;
  nvmm)        A=programador; M=nvidia/minimaxai/minimax-m3.1-flash ;;
  nvglm)       A=programador; M=nvidia/z-ai/glm-5.3-flash ;;
  libre)       A=programador; M=${FREE_CHAIN%% *}; LIBRE=1 ;;
  local)  [ -n "${POS[0]}" ] || { usage; exit 2; }
          exec "$TOOLS/bin/local.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  hermes) exec "$TOOLS/bin/hermes.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  gemini) GEMINI_MODEL="${GEMINI_MODEL:-gemini-4-carbon-high}"; export GEMINI_MODEL
          exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  gpro)   GEMINI_MODEL="${GEMINI_MODEL:-gemini-4-hydrogen-xhigh}"; export GEMINI_MODEL
          exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  gneon)  GEMINI_MODEL="${GEMINI_MODEL:-gemini-4-neon-xhigh}"; export GEMINI_MODEL
          exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  gorch)  GEMINI_MODEL="${GEMINI_MODEL:-gemini-pro-orchestrator}"; export GEMINI_MODEL
          exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  claude2) exec "$TOOLS/bin/claude2.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  cds) exec "$TOOLS/bin/cds.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  cfree) exec "$TOOLS/bin/cfree.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  list)   ls ~/.config/opencode/agent; exit ;;
  *) usage; exit 2 ;;
esac
[ -f "$BRIEF" ] || { echo "usage: team.sh <rol> [--gate \"<cmd>\"] <brief.md> [dir]"; exit 2; }
BRIEF_ABS="$(cd "$(dirname "$BRIEF")" && pwd)/$(basename "$BRIEF")"
T=$(basename "$BRIEF" .md)
perth() { date -u -d '+8 hours' "$@"; }   # Perth = UTC+8 fijo (WA no tiene horario de verano)

# --- hora pico DeepSeek: lun-vie 09-12 y 14-18 Perth ---
PDOW=$(perth +%u); PH=$((10#$(perth +%H))); PEAK=0
if (( PDOW <= 5 && ( (PH >= 9 && PH < 12) || (PH >= 14 && PH < 18) ) )); then PEAK=1; fi
# --- tope diario API directa DeepSeek (costo de step-finish de OpenCode; x2 en pico por seguridad) ---
check_ds_cap() {
  DIRECT=0; case "$M" in deepseek/*) DIRECT=1 ;; esac
  if [ $DIRECT = 1 ]; then
    read -r SPENT REQS < <(node "$LIB" today "$SPEND")
    if awk -v s="$SPENT" -v c="$CAP" 'BEGIN{exit !(s>=c)}'; then
      echo "team.sh: tope diario DeepSeek alcanzado (\$$SPENT >= \$$CAP, $REQS req). Paso a 'gemini' (Google AI Pro)." >&2
      [ -n "${HB:-}" ] && kill $HB 2>/dev/null
      GEMINI_MODEL="${GEMINI_MODEL:-gemini-4-carbon-high}"; export GEMINI_MODEL
      exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}"
    fi
  fi
  [ $DIRECT = 1 ] && [ $PEAK = 1 ] && [ -z "$TEAM_NO_PEAK_WARN" ] && \
    echo "team.sh: AVISO hora pico DeepSeek ($(perth +%H:%M) Perth): cuesta el doble; tandas largas mejor fuera de 09-12/14-18." >&2
}
go_fallback() {
  case "$M" in
    opencode-go/deepseek-v4.1-flash) M=deepseek/deepseek-flash ;;
    opencode-go/deepseek-v4-pro)     M=deepseek/deepseek-v4-pro ;;
    opencode-go/*)
      echo "team.sh: Go sin cuota, paso a gemini-4-carbon-high" >&2
      [ -n "${HB:-}" ] && kill $HB 2>/dev/null
      GEMINI_MODEL=gemini-4-carbon-high; export GEMINI_MODEL
      exec "$TOOLS/bin/gemini.sh" ${GATE:+--gate "$GATE"} "${POS[@]}" ;;
  esac
  echo "team.sh: Go sin cuota, paso a $M" >&2
  check_ds_cap
}
GO_LIM="$TOOLS/.go_limit_$(perth +%F)"; GO_FB=0
if [[ "$M" == opencode-go/* ]] && [ -f "$GO_LIM" ]; then GO_FB=1; go_fallback; else check_ds_cap; fi

LOGDIR="$TOOLS/briefs/runs"; mkdir -p "$LOGDIR"
START=$(date +%s); TOTCOST=0; TOTIN=0; TOTOUT=0; TOTCR=0; TOTREQ=0; SID=""
SESS="$TOOLS/briefs/sessions"; mkdir -p "$SESS"
if [ -n "$PREV" ]; then SID=$(cat "$SESS/$PREV.sid" 2>/dev/null); [ -z "$SID" ] && { echo "team.sh: no hay sesion guardada para '$PREV' ($SESS)"; exit 2; }; fi
# ponytail: CONTEXT.md prefijo fijo solo en sesion nueva (en --seguir el bot ya lo tiene)
MSG="$(cat "$BRIEF_ABS")"; [ -z "$SID" ] && [ -f "$DIR/CONTEXT.md" ] && MSG="# CONTEXTO DEL PROYECTO (no explores el repo para saber esto)
$(cat "$DIR/CONTEXT.md")

# ORDEN
$MSG"
run_agent() { # $1 = mensaje; si SID ya existe continua la misma sesion
  local log="$LOGDIR/$T.$(date +%Y%m%d-%H%M%S).jsonl" c i o cr n s rc wd psz=-1 idle=0
  local pidf="$log.pid" killed="$log.killed" errf="$log.err"
  # ponytail: watchdog; si tras step_finish stop el log no crece en 20 s, mata el arbol de opencode (proceso muerto = corrida buena)
  (
    while [ ! -s "$pidf" ]; do sleep 1; done; p=$(cat "$pidf")
    while kill -0 "$p" 2>/dev/null; do sleep 5
      sz=$(stat -c %s "$log" 2>/dev/null || echo 0); last=$(tail -n 1 "$log" 2>/dev/null | tr -d '\r')
      if [ "$sz" != "$psz" ]; then psz=$sz; idle=0
      elif (( ++idle >= 4 )) && printf '%s' "$last" | grep -q '"type":"step_finish"' && printf '%s' "$last" | grep -q '"reason":"stop"'; then
        : > "$killed"; echo "team.sh: watchdog mató opencode colgado tras step_finish stop" >&2
        taskkill //F //T //PID "$(cat "/proc/$p/winpid" 2>/dev/null || ps -W | awk -v p="$p" '$1==p{print $4}')" >/dev/null 2>&1; exit 0
      fi
    done
  ) & wd=$!
  ( echo $BASHPID > "$pidf"; cd "$DIR" && opencode run --agent "$A" ${M:+-m "$M"} --auto --archived --format json \
      ${SID:+--session "$SID"} --title "$ROLE $T" "$1" < /dev/null 2>"$errf" ) | tee "$log" | node "$LIB" filter
  rc=${PIPESTATUS[0]}
  kill "$wd" 2>/dev/null; wait "$wd" 2>/dev/null
  [ -s "$errf" ] && cat "$errf" >&2
  [ -f "$killed" ] && rc=0
  if [ $rc -ne 0 ] && [ $GO_FB = 0 ] && [[ "$M" == opencode-go/* ]] && grep -qiE 'provider\.go-limit|usage limit reached' "$log" "$errf" 2>/dev/null; then
    rm -f "$errf"; GO_FB=1; : > "$GO_LIM"; go_fallback; sleep 1; run_agent "$1"; return $?
  fi
  rm -f "$errf"
  read -r c i o cr n s < <(node "$LIB" sum "$log")
  [ $PEAK = 1 ] && [ $DIRECT = 1 ] && c=$(awk -v c="$c" 'BEGIN{printf "%.6f", c*2}')
  [ -z "$SID" ] && [ "$s" != "-" ] && SID="$s"
  TOTCOST=$(awk -v a="$TOTCOST" -v b="$c" 'BEGIN{printf "%.6f", a+b}')
  TOTIN=$((TOTIN+i)); TOTOUT=$((TOTOUT+o)); TOTCR=$((TOTCR+cr)); TOTREQ=$((TOTREQ+n))
  [ $DIRECT = 1 ] && printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(perth +%F)" "$M" "$c" "$n" "$T" "$(perth +%T)" >> "$SPEND"
  return $rc
}

case "$ROLE" in ember|emberi) EM=ember;; mimo) EM=mimo;; grok|groki) EM=grok;; minimax|minimaxi) EM=minimax;; libre) EM=libre;; *) EM="";; esac
[ -n "$EM" ] || case "${M:-$ROLE}" in *deepseek*|ds|free) EM=deepseek;; *kimi-k3*) EM=kimi3;; *kimi*) EM=kimi;; *flash*) EM=glmflash;; *) EM=glmcode;; esac
node "$TOOLS/office/quota.js" >/dev/null 2>&1
node "$TOOLS/office/say.js" $EM task "$T" en_curso "START> role=$ROLE model=${M:-agent}" >/dev/null 2>&1
# ponytail: heartbeat cada 45 s con nro de pasos del run log, para que la oficina se mueva en vivo
CAPS=$(grep -oiE '(tope|max|cap)[^0-9]{0,20}[0-9]+ ?pasos' "$BRIEF_ABS" | grep -oE '[0-9]+' | head -1); CAPS=${CAPS:-30}
# ponytail: heartbeat 15 s; pct = pasos/tope del brief (default 30), est = minutos totales proyectados (dashboard muestra "de ~N min")
( while sleep 15; do f=$(ls -t "$LOGDIR/$T".*.jsonl 2>/dev/null | head -1); n=$(grep -c '"tool_use"' "$f" 2>/dev/null); n=${n:-0}; el=$(( $(date +%s) - START ))
  pct=$(( n*100/CAPS )); (( pct>95 )) && pct=95; est=0; (( n>0 )) && est=$(( (el*CAPS/n + 59)/60 ))
  # ponytail: tokens del run + gasto DeepSeek del dia (tope solo aplica a API directa; otros roles cap=0)
  read -r hc hi ho hcr _ _ < <(node "$LIB" sum "$f" 2>/dev/null); read -r hd _ < <(node "$LIB" today "$SPEND" 2>/dev/null)
  tok=$(( (${hi:-0}+${ho:-0})/1000 ))k+$(( ${hcr:-0}/1000 ))kcache; hoy=$(awk -v a="${hd:-0}" -v b="${hc:-0}" -v d=$DIRECT 'BEGIN{printf "%.3f", a+(d?b:0)}')
  node "$TOOLS/office/say.js" $EM task "$T" en_curso "pct=$pct est=${est}m $n/$CAPS pasos, ${el}s tok=$tok hoy=$hoy cap=$([ $DIRECT = 1 ] && echo $CAP || echo 0)" >/dev/null 2>&1; done ) & HB=$!
run_agent "$MSG"; rc=$?; TRY=0; GRC=""
if [ "${LIBRE:-0}" = 1 ]; then
  read -ra _lchain <<< "$FREE_CHAIN"; _li=0
  while :; do
    _llog=$(ls -t "$LOGDIR/$T".*.jsonl 2>/dev/null | head -1)
    { [ $rc -ne 0 ] && [ -n "$_llog" ] && grep -qiE 'quota|rate.?limit|429|unavailable|exhausted|insufficient' "$_llog"; } || break
    _li=$((_li+1))
    if [ "$_li" -ge "${#_lchain[@]}" ]; then echo "ESCALATE: FREE_CHAIN agotada"; rc=3; break; fi
    M="${_lchain[$_li]}"; SID=""; echo "libre: cambio a $M"
    run_agent "$MSG"; rc=$?
  done
fi
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then
  while :; do
    GOUT=$(cd "$DIR" && bash -c "$GATE" 2>&1); GRC=$?
    echo "---- gate rc=$GRC (reintento $TRY/$RETRIES): $GATE"; printf '%s\n' "$GOUT" | tail -n 15
    [ $GRC -eq 0 ] && break
    if [ $TRY -ge $RETRIES ] || [ -z "$SID" ]; then
      echo "ESCALATE: gate '$GATE' sigue fallando (rc=$GRC) tras $TRY reintentos (rol=$ROLE modelo=${M:-agent}). Siguiente nivel: code -> multi -> pro -> Claude."
      rc=3; break
    fi
    TRY=$((TRY+1))
    run_agent "La puerta automatica fallo (comando: $GATE, rc=$GRC). Ultimas 60 lineas de su salida:
\`\`\`
$(printf '%s\n' "$GOUT" | tail -n 60)
\`\`\`
No repitas lo mismo: cambia de enfoque (otra hipotesis, otro archivo o metodo). Si es fatal (permiso, falta dependencia), responde STOP: <motivo>. Corrige con el diff minimo, sin ampliar alcance, y vuelve a entregar el reporte en el mismo formato. Reintento $TRY de $RETRIES."
    rc=$?; [ $rc -ne 0 ] && break
  done
fi
DUR=$(( $(date +%s) - START )); [ -n "$SID" ] && echo "$SID" > "$SESS/$T.sid"   # para --seguir $T
TODAY=""; [ $DIRECT = 1 ] && TODAY=" hoy=\$$(node "$LIB" today "$SPEND" | cut -d' ' -f1)/\$$CAP"
echo "team.sh: rol=$ROLE modelo=${M:-agent} rc=$rc reintentos=$TRY req=$TOTREQ in=$TOTIN (cache $TOTCR) out=$TOTOUT costo=\$$TOTCOST$TODAY ${DUR}s" >&2
printf '{"ts":"%s","brief":"%s","role":"%s","model":"%s","rc":%d,"retries":%d,"gate_rc":"%s","req":%d,"in":%d,"cache":%d,"out":%d,"cost":%s,"peak":%d,"sec":%d}\n' \
  "$(date -u +%FT%TZ)" "$T" "$ROLE" "${M:-agent}" "$rc" "$TRY" "$GRC" "$TOTREQ" "$TOTIN" "$TOTCR" "$TOTOUT" "$TOTCOST" "$PEAK" "$DUR" >> "$TRACE"
kill $HB 2>/dev/null
if [ $rc -eq 0 ]; then node "$TOOLS/office/say.js" $EM task "$T" hecha "DONE> role=$ROLE ok \$$TOTCOST ${DUR}s" >/dev/null 2>&1
else node "$TOOLS/office/say.js" $EM task "$T" pendiente "FALLO rc=$rc role=$ROLE, Claude revisa" >/dev/null 2>&1
     node "$TOOLS/office/say.js" $EM bug "$T" abierto alta "team.sh rc=$rc role=$ROLE" >/dev/null 2>&1; fi
node "$TOOLS/office/quota.js" >/dev/null 2>&1
node "$TOOLS/office/say.js" $EM status idle "libre" >/dev/null 2>&1
exit $rc
