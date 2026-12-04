$ErrorActionPreference = 'Stop'
$installDirectory = [IO.Path]::GetFullPath($PSScriptRoot)
$expectedRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs'))
if (-not $installDirectory.StartsWith(
        $expectedRoot + [IO.Path]::DirectorySeparatorChar,
        [StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing to remove an installation outside $expectedRoot"
}

$running = Get-CimInstance Win32_Process -Filter "Name = 'FlipperZeroEmu.exe'" |
    Where-Object { $_.ExecutablePath -and
        $_.ExecutablePath.StartsWith($installDirectory, [StringComparison]::OrdinalIgnoreCase) }
if ($running) {
    throw 'Close Flipper Zero Emulator before uninstalling it.'
}

$shell = New-Object -ComObject WScript.Shell
$shortcutPaths = @(
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Flipper Zero Emulator\Flipper Zero Emulator.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Flipper Zero Emulator.lnk'))
foreach ($shortcut in $shortcutPaths) {
    if (Test-Path -LiteralPath $shortcut) {
        [IO.File]::Delete($shortcut)
    }
}
$startFolder = Join-Path ([Environment]::GetFolderPath('Programs')) 'Flipper Zero Emulator'
if (Test-Path -LiteralPath $startFolder) {
    $remaining = Get-ChildItem -LiteralPath $startFolder -Force
    if (-not $remaining) { [IO.Directory]::Delete($startFolder) }
}
Remove-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\FlipperZeroEmu' `
    -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $installDirectory -Recurse -Force
Write-Host 'Flipper Zero Emulator was removed. WSL device data and QEMU cache were kept.'
