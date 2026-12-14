# make_shortcut.ps1 - Crea el acceso directo "Equipo IA flotante.lnk" al electron.exe.
# Lo crea en %USERPROFILE%\Desktop y, si existe, en el escritorio de OneDrive.
# Uso:
#   powershell -ExecutionPolicy Bypass -File .\make_shortcut.ps1

$ErrorActionPreference = 'Stop'

$aikit    = if ($env:AIKIT_HOME) { $env:AIKIT_HOME } else { Split-Path -Parent $PSScriptRoot }
$project  = if ($env:AIKIT_PROJECT) { $env:AIKIT_PROJECT } else { (Get-Location).Path }
$dir      = Join-Path $aikit 'float'
$electron = Join-Path $project 'node_modules\electron\dist\electron.exe'
if (-not (Test-Path $electron)) {
  Write-Error "No encuentro electron.exe en $electron"
  exit 1
}

$shell = New-Object -ComObject WScript.Shell

$destinos = @()
$desk = [Environment]::GetFolderPath('Desktop')
if ($desk -and (Test-Path $desk)) { $destinos += $desk }
foreach ($v in @('OneDrive', 'OneDriveCommercial', 'OneDriveConsumer')) {
  $od = [Environment]::GetEnvironmentVariable($v)
  if ($od) {
    $odDesk = Join-Path $od 'Desktop'
    if (Test-Path $odDesk) { $destinos += $odDesk }
  }
}

$creados = 0
foreach ($d in ($destinos | Select-Object -Unique)) {
  $lnk = Join-Path $d 'Equipo IA flotante.lnk'
  $sc  = $shell.CreateShortcut($lnk)
  $sc.TargetPath       = $electron
  $sc.Arguments        = '"' + $dir + '"'
  $sc.WorkingDirectory = $dir
  $sc.Description      = 'Ventana flotante Equipo IA (Electron)'
  $sc.Save()
  Write-Output "OK: $lnk"
  $creados++
}

if ($creados -eq 0) {
  Write-Error 'No encontre ningun escritorio donde crear el acceso directo.'
  exit 1
}
Write-Output "Listo: $creados acceso(s) directo(s) creado(s)."
