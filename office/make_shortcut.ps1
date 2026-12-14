# make_shortcut.ps1 - Crea el acceso directo "Oficina Agentes.lnk" al dashboard.
# Lo crea en %USERPROFILE%\Desktop y, si existe, tambien en el escritorio de
# OneDrive. Uso:
#   powershell -ExecutionPolicy Bypass -File .\make_shortcut.ps1

$ErrorActionPreference = 'Stop'

$aikit  = if ($env:AIKIT_HOME) { $env:AIKIT_HOME } else { Split-Path -Parent $PSScriptRoot }
$dir    = Join-Path $aikit 'office'
$target = Join-Path $dir 'index.html'
if (-not (Test-Path $target)) {
  Write-Error "No encuentro index.html en $dir"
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
  $lnk = Join-Path $d 'Oficina Agentes.lnk'
  $sc  = $shell.CreateShortcut($lnk)
  $sc.TargetPath       = $target
  $sc.WorkingDirectory = $dir
  $sc.Description      = 'Oficina virtual de agentes (file://, sin servidor)'
  $sc.Save()
  Write-Output "OK: $lnk"
  $creados++
}

if ($creados -eq 0) {
  Write-Error 'No encontre ningun escritorio donde crear el acceso directo.'
  exit 1
}
Write-Output "Listo: $creados acceso(s) directo(s) creado(s)."
