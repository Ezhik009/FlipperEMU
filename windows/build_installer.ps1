$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$payload = Join-Path $repo 'dist/FlipperZeroEmu-Windows.zip'
if (-not (Test-Path -LiteralPath $payload)) {
    throw 'Build the portable Windows package first with windows/build_windows.ps1.'
}
$staging = Join-Path $repo 'dist/installer-staging'
New-Item -ItemType Directory -Force -Path $staging | Out-Null
Copy-Item -LiteralPath $payload -Destination (Join-Path $staging 'FlipperZeroEmu-Windows.zip') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'installer/Install.ps1') `
    -Destination (Join-Path $staging 'Install.ps1') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'installer/Uninstall.ps1') `
    -Destination (Join-Path $staging 'Uninstall.ps1') -Force

$installer = Join-Path $repo 'dist/FlipperZeroEmu-Setup.exe'
$sed = Join-Path $staging 'FlipperZeroEmu-Setup.sed'
$sedContent = @"
[Version]
Class=IEXPRESS
SEDVersion=3
[Options]
PackagePurpose=InstallApp
ShowInstallProgramWindow=1
HideExtractAnimation=1
UseLongFileName=1
InsideCompressed=1
CompressionType=MSZIP
CompressionLevel=1
CAB_FixedSize=0
CAB_ResvCodeSigning=0
RebootMode=N
InstallPrompt=
DisplayLicense=
FinishMessage=Flipper Zero Emulator is installed. Use the desktop or Start menu shortcut to launch it.
TargetName=$installer
FriendlyName=Flipper Zero Emulator Setup
AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -File Install.ps1
PostInstallCmd=<None>
AdminQuietInstCmd=
UserQuietInstCmd=
SourceFiles=SourceFiles
[Strings]
FILE0="FlipperZeroEmu-Windows.zip"
FILE1="Install.ps1"
FILE2="Uninstall.ps1"
[SourceFiles]
SourceFiles0=$staging\
[SourceFiles0]
%FILE0%=
%FILE1%=
%FILE2%=
"@
Set-Content -LiteralPath $sed -Value $sedContent -Encoding ASCII

$iexpress = Join-Path $env:WINDIR 'System32/iexpress.exe'
$old = Get-CimInstance Win32_Process -Filter "Name = 'iexpress.exe'" |
    Where-Object { $_.CommandLine -like "*$sed*" }
foreach ($process in $old) { Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue }
Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath (Join-Path $repo 'dist/~FlipperZeroEmu-Setup.CAB') `
    -Force -ErrorAction SilentlyContinue
$process = Start-Process -FilePath $iexpress -ArgumentList @('/N', $sed) `
    -Wait -PassThru -WindowStyle Hidden
if ($process.ExitCode -ne 0) { throw "IExpress failed with exit code $($process.ExitCode)" }
if (-not (Test-Path -LiteralPath $installer)) { throw 'IExpress did not create the setup executable.' }
$expectedMinSize = (Get-Item -LiteralPath $payload).Length
if ((Get-Item -LiteralPath $installer).Length -lt $expectedMinSize) {
    throw 'The setup executable does not contain its full payload.'
}
Write-Host "Installer: $installer"
