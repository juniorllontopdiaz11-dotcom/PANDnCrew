#!/bin/bash
# ponytail: heavy-workshare to GLM via OpenCode Go ($10/mo plan) so Claude/DeepSeek tokens last.
# usage: worker.sh <brief-file> [model] [dir]
#   worker.sh brief.md                       # glm-5.3, cwd
#   worker.sh brief.md opencode-go/glm-5.3-flash "/path/to/project"
set -e
BRIEF="$1"; MODEL="${2:-opencode-go/glm-5.3}"; DIR="${3:-$PWD}"
[ -f "$BRIEF" ] || { echo "usage: worker.sh <brief-file> [model] [dir]"; exit 2; }
cd "$DIR"
exec opencode run -m "$MODEL" --auto --archived --title "worker $(basename "$BRIEF" .md)" "$(cat "$BRIEF")"
