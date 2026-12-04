param([string]$InstallDirectory)

$ErrorActionPreference = 'Stop'
$payload = Join-Path $PSScriptRoot 'FlipperZeroEmu-Windows.zip'
if (-not (Test-Path -LiteralPath $payload)) {
    throw "Installer payload is missing: $payload"
}
if ([string]::IsNullOrWhiteSpace($InstallDirectory)) {
    $InstallDirectory = Join-Path $env:LOCALAPPDATA 'Programs\FlipperZeroEmu'
}
$InstallDirectory = [IO.Path]::GetFullPath($InstallDirectory)
New-Item -ItemType Directory -Force -Path $InstallDirectory | Out-Null
Write-Host "Installing Flipper Zero Emulator to $InstallDirectory"
Expand-Archive -LiteralPath $payload -DestinationPath $InstallDirectory -Force

$exe = Join-Path $InstallDirectory 'FlipperZeroEmu.exe'
if (-not (Test-Path -LiteralPath $exe)) {
    throw 'The extracted package does not contain FlipperZeroEmu.exe.'
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall.ps1') `
    -Destination (Join-Path $InstallDirectory 'Uninstall.ps1') -Force

$shell = New-Object -ComObject WScript.Shell
$programs = [Environment]::GetFolderPath('Programs')
$startFolder = Join-Path $programs 'Flipper Zero Emulator'
New-Item -ItemType Directory -Force -Path $startFolder | Out-Null
foreach ($shortcutPath in @(
        (Join-Path $startFolder 'Flipper Zero Emulator.lnk'),
        (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Flipper Zero Emulator.lnk'))) {
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $exe
    $shortcut.WorkingDirectory = $InstallDirectory
    $shortcut.Description = 'Run Momentum in the Flipper Zero emulator'
    $shortcut.Save()
}

$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\FlipperZeroEmu'
New-Item -Path $uninstallKey -Force | Out-Null
Set-ItemProperty -Path $uninstallKey -Name DisplayName -Value 'Flipper Zero Emulator'
Set-ItemProperty -Path $uninstallKey -Name DisplayVersion -Value '0.1.1'
Set-ItemProperty -Path $uninstallKey -Name Publisher -Value 'FlipperZeroEmu'
Set-ItemProperty -Path $uninstallKey -Name InstallLocation -Value $InstallDirectory
$uninstaller = Join-Path $InstallDirectory 'Uninstall.ps1'
Set-ItemProperty -Path $uninstallKey -Name UninstallString `
    -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstaller`""
Write-Host 'Installation complete. Start the app from the desktop or Start menu shortcut.'
