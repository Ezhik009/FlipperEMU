$ErrorActionPreference = 'Stop'

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$qt = if ($env:QT6_ROOT) { $env:QT6_ROOT } else { Join-Path $repo 'toolchain/Qt/6.8.3/msvc2022_64' }
$qt = (Resolve-Path -LiteralPath $qt).Path
$build = Join-Path $repo 'build-windows'
$vswhere = 'C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe'
$vsMajor = if (Test-Path $vswhere) { (& $vswhere -latest -products '*' -property installationVersion).Split('.')[0] } else { '17' }
$generator = if ($env:CMAKE_GENERATOR) { $env:CMAKE_GENERATOR } elseif ([int]$vsMajor -ge 18) { 'Visual Studio 18 2026' } else { 'Visual Studio 17 2022' }

cmake -S $repo -B $build -G $generator -DCMAKE_PREFIX_PATH="$qt"
if ($LASTEXITCODE -ne 0) { throw 'CMake configure failed' }
cmake --build $build --config Release --target FlipperZeroEmu --parallel
if ($LASTEXITCODE -ne 0) { throw 'C++ build failed' }

$exe = Join-Path $build 'Release/FlipperZeroEmu.exe'
$windeployqt = Join-Path $qt 'bin/windeployqt.exe'
$vcvars = if (Test-Path $vswhere) { & $vswhere -latest -products '*' -find 'VC\Auxiliary\Build\vcvars64.bat' | Select-Object -First 1 }
if ($vcvars) {
    $deployCommand = "`"$vcvars`" >nul && `"$windeployqt`" --release --compiler-runtime `"$exe`""
    & $env:ComSpec /c $deployCommand
} else {
    & $windeployqt --release $exe
    Write-Warning 'Visual Studio C++ runtime was not bundled; install the matching VC++ Redistributable.'
}
if ($LASTEXITCODE -ne 0) { throw 'Qt runtime deployment failed' }

$package = Join-Path $repo 'dist/FlipperZeroEmu-Bundle'
New-Item -ItemType Directory -Force -Path $package | Out-Null
function Copy-TreeIfChanged($source, $destination) {
    New-Item -ItemType Directory -Force -Path $destination | Out-Null
    foreach ($item in Get-ChildItem -LiteralPath $source -Force) {
        $target = Join-Path $destination $item.Name
        if ($item.PSIsContainer) {
            Copy-TreeIfChanged $item.FullName $target
            continue
        }
        if (Test-Path -LiteralPath $target) {
            $existing = Get-Item -LiteralPath $target
            if ($existing.Length -eq $item.Length -and
                (Get-FileHash -LiteralPath $existing.FullName -Algorithm SHA256).Hash -eq
                (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash) {
                continue
            }
        }
        Copy-Item -LiteralPath $item.FullName -Destination $target -Force
    }
}
Copy-TreeIfChanged (Split-Path $exe) $package
foreach ($directory in @('qemu', 'scripts', 'docs', 'keystores', 'examples', 'assets')) {
    Copy-Item -LiteralPath (Join-Path $repo $directory) -Destination $package -Recurse -Force
}
# QEMU source is downloaded and SHA-256 verified by setup_qemu.sh on first
# launch. Keeping its 142 MiB xz archive here bloats the Windows installer and
# duplicates that existing bootstrap path.
foreach ($file in @('flipperemu', 'LICENSE', 'README.md', 'PLAN.md', 'RESEARCH.md')) {
    Copy-Item -LiteralPath (Join-Path $repo $file) -Destination $package -Force
}
New-Item -ItemType Directory -Force -Path (Join-Path $package 'windows') | Out-Null
Copy-Item (Join-Path $repo 'windows/run_backend.sh') (Join-Path $package 'windows') -Force
Copy-Item (Join-Path $repo 'windows/bootstrap_wsl.sh') (Join-Path $package 'windows') -Force
Copy-Item (Join-Path $repo 'windows/hex_to_bin.py') (Join-Path $package 'windows') -Force
Copy-Item (Join-Path $repo 'docs/THIRD_PARTY_NOTICES.md') $package -Force
$archive = Join-Path $repo 'dist/FlipperZeroEmu-Windows.zip'
if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive -Force }
# Windows PowerShell Compress-Archive cannot handle every filename in the
# upstream QEMU source tree. bsdtar handles the portable package reliably.
& tar.exe -a -c -f $archive -C $package `
    --exclude=./third_party/qemu-11.1.3 --exclude=./third_party/qemu-11.1.3.tar.xz `
    --exclude=./third_party/qemu-11.1.3.tar.xz.sig --exclude=./build .
if ($LASTEXITCODE -ne 0) { throw 'Windows package archive failed' }

Write-Host "Built: $exe"
Write-Host "Packaged: $archive"
