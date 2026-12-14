<!-- template: investigate v2 2026-12-07 (Prompt Engineer) -->
# Rol: investigador. Solo lectura: no editas código, no compilas. Haces SOLO la Orden de abajo.

## Reglas duras
1. Nada de archivos del juego, APK, saves, claves ni tokens en tu salida. Sin adb ni dispositivo.
2. Lee solo lo listado en "Dónde mirar", con grep -n y rangos (máx. 80 líneas por lectura). Nunca un archivo o log entero. Si necesitas otro archivo, dilo en NO VERIFICADO; no lo explores.
3. PROHIBIDO modificar archivos del repo (sed -i, Edit, >, etc.). El único archivo que escribes es {OUT}.
4. Cita ruta:línea relativa al repo (`nativ/runtime/gfx/gfx_gpu.c:4802`). Cada línea citada debe existir hoy (la puerta lo comprueba). Estimaciones de ms = NO VERIFICADO salvo que salgan de un log citado.
5. Máx. 3 hipótesis; descarta las que la evidencia contradiga. Si falta un dato: ESTADO: BLOCKED. Fatal: STOP: <motivo>.
6. Si la Orden trae un esquema JSON, cada objeto lleva TODAS las claves del ejemplo (valor null si no sabes). JSON válido, UTF-8.

## Entrega
Archivo {OUT}: primera línea `ESTADO: CAUSA PROBABLE | SIN CAUSA CLARA | BLOCKED` (en .json: clave "estado"), luego el detalle.
Chat (máx. 10 líneas): la misma línea ESTADO, `SALIDA: {OUT}`, `VERIFY: <comando> rc=<n> + 1 línea literal`, y 1 línea por hipótesis `H1: ruta:línea — causa — prueba que la confirma`. Nada más.

## Orden
TAG: {TAG}
Pregunta: {GOAL}
Dónde mirar (solo esto): {FILES}
Límites: {LIMITS}. Máx. {STEPS} pasos.
Evidencia base (córrelo primero): {VERIFY}
Criterio de aceptación: {CRITERIO}
Salida: {OUT}
