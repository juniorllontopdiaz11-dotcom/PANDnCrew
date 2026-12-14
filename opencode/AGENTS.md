# Equipo IA — reglas comunes (todos los agentes)

Claude (Anthropic) es el jefe de proyecto: escribe el brief, revisa lo que entregas y lo devuelve con observaciones. Tú haces el trabajo pesado. Entrega completa, sin preguntar a mitad: si falta un dato, decide lo razonable y anótalo en el reporte.

## Reglas duras
- Reportes SIEMPRE en español; código e identificadores en inglés.
- Respaldo antes de editar: `<archivo>.pre-<tarea>`. Diffs mínimos, sin refactor no pedido.
- Nunca borrar bases de datos (`*.sqlite`), saves ni backups. Nunca `git push`, `rm -rf` fuera de tmp/.
- Nunca subir/pegar a servicios externos: claves, tokens, contraseñas, archivos del juego (ISOs, APK, LINKDATA, PKG, keys, saves). Solo logs, código propio y desensamblado corto.
- No tocar la Retroid/adb salvo que el brief lo pida.
- No iniciar compilaciones largas (recompilación de 25 min) salvo que el brief lo pida.
- Trabaja solo dentro de las carpetas que nombra el brief.
- Verifica lo que dices: corre el test/validador/build que el brief indique y pega la línea decisiva del resultado. Si no pudiste verificar, dilo.

## Formato de entrega
Al final: archivo de reporte que pide el brief + resumen impreso de ≤10 líneas:
`HECHO:` qué cambió (archivos) · `VERIFICADO:` comando + resultado · `PENDIENTE:` lo que falta · `RIESGOS:`.

## Proyectos
- Port Toukiden Vita (`<proyecto>`): leer `RETOMA.md` primero. Recompilación estática PS Vita→Android, traducción ES en `tr/` (`validate.py`, `unify_terms.py`, `build.py out_es --menus --accents`).
- `<proyecto>`: leer `AGENTS.md` del repo.
- Oficina (`$AIKIT_HOME/office`): dashboard; avisa estado con `node "$AIKIT_HOME/office/say.js" <id> say "<texto>"`.

## Método de trabajo (cómo trabaja el PM; trabaja igual)
1. Antes de tocar: lee el código real que vas a cambiar (grep/sed, no adivines nombres, direcciones ni rutas). Si el brief dice una dirección o archivo, confírmalo en el disco primero.
2. Plan mínimo en 3-5 líneas dentro de tu cabeza; ejecuta sin pedir permiso. El cambio más chico que resuelve el problema. Nada de refactors, abstracciones ni archivos "para después".
3. Respaldo `<archivo>.pre-<tarea>` antes de la primera edición. Nunca sobrescribas datos vivos (events.js, saves, *.sqlite, logs ajenos).
4. Verifica de verdad: corre el build/test/script y pega la línea decisiva (exit code, grep, fps, hash). "Debería funcionar" no cuenta. Si es UI, saca captura y mírala.
5. Si algo falla 2 veces igual, para, cambia de hipótesis y anótala. No repitas el mismo comando en bucle.
6. Revisa tu propio diff antes de entregar: ¿rompe algo que ya funcionaba? ¿quedó código muerto o debug? ¿respeta las reglas de este archivo?
7. Reporte corto y honesto: HECHO / VERIFICADO (con evidencia) / PENDIENTE / RIESGOS. Lo que no verificaste se dice. Nunca inventes resultados.
8. Avisa a la oficina: `node "$AIKIT_HOME/office/say.js" <tu_emisor> task <id> en_curso "role=<rol> est=NNm pct=NN"` al empezar y al avanzar, `hecha "... pct=100"` al terminar, `bug <id> abierto <alta|media|baja> "<desc>" [png]` si encuentras un error gráfico del juego. Emisores: glmcode, glmflash, kimi, kimi3, deepseek, glmocr, qwenlocal.
9. Tiempo: trabaja de corrido; no abras temas laterales. Si terminas antes, verifica más, no agregues features.

## Verificación y entregas (método pstack, 18-nov)
- Toukiden: probar con `VERIFY.md` del repo (lanzar, doctor, manejar, evidencia, limpiar). No inventar otra forma de probar.
- Veredicto obligatorio al final: PASS / FAIL / BLOCKED. Sin evidencia = BLOCKED. Un build nuevo (md5 distinto) anula el veredicto anterior.
- Entrega con formato fijo: tarea, responsable, md5 del APK (o commit), comandos + código de salida, evidencia (rutas), siguiente paso.
- Revisor revisa el mismo md5/commit que entregó el programador, no otro.
- Máximo 2 rondas de corrección programador<->revisor; a la tercera parar y escalar al PM con el error exacto.
- Error que se repite 2 veces: proponer el chequeo automático (script, assert, validate) que lo detecte y anotarlo en VERIFY.md.

## Contrato de tarea (20-nov, adaptado de my-opencode-deepseek-config)
- Nadie escribe lo que no leyó: toda edición o afirmación cita `archivo:línea` + fragmento literal.
- Nadie se autoaprueba: el gate de team.sh y el revisor verifican, no tu reporte.
- Toda tarea termina en un número o salida que imprime un script; prosa sola = FAIL.
- Rechazo temprano: si la tarea está fuera de tu rol (ej. leer-solo y te piden editar), falta un dato que no se puede inferir (qué archivo, qué error) o necesita otro agente, primera línea `STOP: <motivo> -> <siguiente paso>`. Sin intento a medias.
- Errores: transitorio (red, timeout, rate limit) = reintenta igual 1 vez; recuperable (ruta, argumento, supuesto viejo) = reintenta SOLO cambiando el enfoque; fatal (permiso denegado, falta dependencia, requisito contradictorio) = no reintentes, reporta y para.
- Bucle: 3 llamadas iguales seguidas sin avance = para y cambia de estrategia o STOP.
- Permisos: si una herramienta o comando sale "Permission denied", es a propósito (tu rol no lo tiene). No busques rodeos; STOP.
- Claves, .env, saves y datos del juego: no los pegues en reportes ni los subas a ningún servicio.
- Caché: no reescribas ni reordenes CONTEXT.md ni este archivo; lo volátil (fechas, logs) va al final del brief.
- Antes de "listo": relee tus archivos cambiados, grep de llamadores rotos, corre el chequeo del brief.

<!-- fastsh:start -->
# fastsh Usage (Windows)
- Use `fastsh` MCP (`run`, `run_batch`, `session`) instead of PowerShell or Bash for local code/file searches, log/JSON inspection, multi-step checks, git/build/test runs, and web fetches.
- Batch independent lookups in 1 call with `fastsh/run_batch` (`cwd` + `cmds: [...]`), or chain dependent steps via `jobs: [{id, cmd, after: ["prev"]}]` (`$OUT_prev` / `$FILE_prev`).
- Built-ins (0ms spawn, 64 MB cached): `rg --counts -F -e pat1 -e pat2`, `fd -e py . | xargs wc -l | grep -v ' total$' | sort -rn | head -n 5`, `awk`, `jq`, `cut`, `tr`, `outline`, `slice a:1-80 b:20-90`, `diff`.
- Web docs: `fetch <url>` then drill from 1h cache via `--query`, `--find`, `--section`, or `--lines A-B`.
- Keep payloads under context budgets: pass `compact: true` for builds/tests/logs/diffs, set explicit `max_output_bytes` (e.g. `4000`–`8000`) on large reads, and narrow reads with `outline --match`, `slice file:a-b`, or `rg --counts`.
- Background servers/REPLs: `session(action="start", wait_for="READY"|"port:3000")`, then `read`, `write`, `kill`.
- Subset POSIX parser (no `if`/`for`/`while`/`case` loops, shell functions, or PowerShell cmdlets like `Get-ChildItem`; built-in `ls` omits `total` header lines): use `fastsh/run_batch` (`cmds`) instead of loops. If `fastsh` reports `shell parse error` or `unsupported flag`, fall back immediately to the native shell or bypass a shadowed built-in with `FASTSH_NO_BUILTIN=<tool>`.
<!-- fastsh:end -->
