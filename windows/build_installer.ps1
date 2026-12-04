$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$payload = Join-Path $repo 'dist/FlipperZeroEmu-Windows.zip'
if (-not (Test-Path -LiteralPath $payload)) { throw 'Build the portable Windows package first with windows/build_windows.ps1.' }
$makensis = (Get-Command makensis.exe -ErrorAction SilentlyContinue).Source
if (-not $makensis) { $makensis = (Get-Command makensis -ErrorAction SilentlyContinue).Source }
if (-not $makensis) {
    $localNsis = Join-Path $env:LOCALAPPDATA 'Tools\NSIS\nsis-3.13\makensis.exe'
    if (Test-Path -LiteralPath $localNsis) { $makensis = $localNsis }
}
if (-not $makensis) { throw 'NSIS is required. Install NSIS 3.13 and add makensis.exe to PATH.' }
$env:FE_REPO = $repo
& $makensis /INPUTCHARSET UTF8 "-DFE_REPO=$repo" (Join-Path $PSScriptRoot 'installer/FlipperZeroEmu.nsi')
if ($LASTEXITCODE -ne 0) { throw "NSIS failed with exit code $LASTEXITCODE" }
$installer = Join-Path $repo 'dist/FlipperZeroEmu-Setup.exe'
if (-not (Test-Path -LiteralPath $installer)) { throw 'NSIS did not create the setup executable.' }
if ((Get-Item $installer).Length -lt ((Get-Item $payload).Length * 0.75)) { throw 'The installer is unexpectedly small; its application payload may be incomplete.' }
Write-Host "Installer: $installer"
