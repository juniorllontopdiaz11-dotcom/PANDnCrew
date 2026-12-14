---
name: design-gate
description: Design the --gate command that decides if a bot's work passes. Use before launching any team.sh order, and when a gate passed but the result was still wrong.
---

# Design a gate

`team.sh --gate "<cmd>"` runs `<cmd>` in the work dir after the bot finishes. Non-zero exit sends the last
60 lines back to the **same** bot session for one retry; still failing prints `ESCALATE`.

## What a good gate checks
- **Code**: it builds clean (`make 2>&1 | grep -c " error"` must be 0), the relevant test passes,
  and a `grep` proves the change is where it should be.
- **Web/UI**: extract the inline script and `node --check` it; a headless screenshot if you have one.
- **Research**: every cited `file:line` exists (`sed -n "<line>p" <file>` non-empty) and required fields
  (`ESTADO:`, `CAMBIOS:`) are present in the output file.
- **Docs/scrub**: `grep` for forbidden strings (secrets, personal paths, names) returns nothing.

## Rules
- The gate must fail on the *original* code, or it proves nothing.
- Keep it in a script file (`briefs/gate_<TAG>.sh`) so you can rerun it by hand.
- `set -e`, print one clear line on failure, `echo GATE_OK` at the end.
- A passing gate is necessary, not sufficient: the lead still reads the diff and tests for real.

## Template
```bash
#!/bin/bash
set -e
make -j4 2>&1 | tee /tmp/build.log | grep " error" && { echo "build errors"; exit 1; } || true
grep -q "retry_max" src/net.c || { echo "change missing"; exit 1; }
./run_tests.sh net
echo GATE_OK
```
