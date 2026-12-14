---
name: write-brief
description: Write a bounded order (brief) for a bot so it succeeds on the first try and spends few tokens. Use before every team.sh launch, when a bot came back with "read a lot, changed nothing", or when a task timed out.
---

# Write a brief

Start from a template in `briefs/templates/` (`code.md`, `investigate.md`, `review.md`, `translate.md`).
The fixed top part is the same every time, so providers cache it and it costs almost nothing.
Fill only the **Orden** block:

| Field | Good | Bad |
|---|---|---|
| TAG | `fixcrash1215` (unique, used for backups `.pre-<TAG>`) | `fix` |
| Objetivo | "In `src/net.c:120-140` the retry loop never stops when `rc==-2`; stop after 3 tries." | "Fix networking." |
| Archivos | `src/net.c` | "whatever is needed" |
| Límites | "max 20 lines, no new files, max 25 steps" | none |
| Criterio | "`make test` passes and `grep -c retry_max src/net.c` = 1" | "works better" |
| Verificación | the exact gate command | "test it" |
| Salida | `briefs/<TAG>.out.md` | chat only |

## Checklist
- [ ] The bot can find the spot with one `grep -n`; line numbers given as hints ("re-locate with grep").
- [ ] New behavior sits behind a knob whose default keeps the old behavior.
- [ ] Nothing in the brief is a secret, a key, a password or private data.
- [ ] The report format asks for `file:line` and the gate rc, max 10 lines.
- [ ] Brief text does not start with `--` (team.sh would read it as a flag).
