# ensure.ps1 - Abre la ventana flotante o muestra la existente (nunca una segunda ventana).
# main.js:239-242 usa requestSingleInstanceLock() y en 'second-instance' hace
# win.showInactive() + win.moveTop(): muestra la ventana sin robar el foco.
# Por eso aqui se relanza SIEMPRE (tambien si ya corre): el lock la vuelve a mostrar si estaba oculta.
# Silencioso y rapido: no consulta procesos, no espera, no imprime nada, nunca devuelve error.

$aikit    = if ($env:AIKIT_HOME) { $env:AIKIT_HOME } else { Split-Path -Parent $PSScriptRoot }
$project  = if ($env:AIKIT_PROJECT) { $env:AIKIT_PROJECT } else { (Get-Location).Path }
$electron = Join-Path $project 'node_modules\electron\dist\electron.exe'
$workdir  = Join-Path $aikit 'float'

try {
  # Relanzar aunque ya corra: el lock de una sola instancia convierte este arranque en
  # 'second-instance' -> win.showInactive(); win.moveTop() (main.js:242), que muestra sin robar foco.
  if (Test-Path -LiteralPath $electron -PathType Leaf) {
    Start-Process -FilePath $electron -ArgumentList '.' -WorkingDirectory $workdir -WindowStyle Hidden -ErrorAction Stop
  }
} catch { }

exit 0
