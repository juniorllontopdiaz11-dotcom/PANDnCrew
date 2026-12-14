#!/bin/bash
# ponytail: local Qwen3.5-4B, plain chat (no tools; OpenCode's 84k-token agent prompt doesn't fit 8k). usage: local.sh <brief.md|"text">
TOOLS="${AIKIT_HOME:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
LLAMA_SERVER="${LLAMA_SERVER:-llama-server}"
LLAMA_MODEL="${LLAMA_MODEL:-$HOME/models/Qwen3.5-4B-Q4_K_M.gguf}"
curl -s -m 2 127.0.0.1:8080/health | grep -q ok || { mkdir -p "$TOOLS/briefs"; "$LLAMA_SERVER" -m "$LLAMA_MODEL" -ngl 99 -fa on -c 8192 --cache-type-k q8_0 --cache-type-v q8_0 --port 8080 --jinja > "$TOOLS/briefs/llama.log" 2>&1 &
  for i in $(seq 60); do curl -s -m 2 127.0.0.1:8080/health | grep -q ok && break; sleep 2; done; }
GATE=""; [ "$1" = "--gate" ] && { GATE="$2"; shift 2; }
P="$1"; [ -f "$P" ] && P="$(cat "$P")"
python -c 'import json,sys;print(json.dumps({"messages":[{"role":"system","content":"Responde corto y directo, en español salvo código."},{"role":"user","content":sys.argv[1]}],"temperature":0.2,"chat_template_kwargs":{"enable_thinking":False}}))' "$P" \
 | curl -s 127.0.0.1:8080/v1/chat/completions -H 'Content-Type: application/json' -d @- \
 | python -c 'import json,sys;d=json.load(sys.stdin);print(d["choices"][0]["message"]["content"]);t=d.get("timings",{});print("[local %.0f tok/s]" % t.get("predicted_per_second",0),file=sys.stderr)'
rc=${PIPESTATUS[2]}
if [ $rc -eq 0 ] && [ -n "$GATE" ]; then bash -c "$GATE" >/dev/null 2>&1 || { echo "ESCALATE: gate fallo ($GATE)"; rc=3; }; fi
exit $rc
