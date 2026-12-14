# Windows x64. Use -PackageDir to install from two local MSYS2 archives.
param([string]$PackageDir)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Join-Path $env:LOCALAPPDATA 'RISC-CPU'
$dest = Join-Path $root 'binutils-2.47-1'
$prefix = 'riscv64-unknown-elf-'
$tools = 'as','ld.bfd','objcopy','objdump','readelf'
if (Test-Path -LiteralPath $dest) {
    foreach ($tool in ($tools + 'ld')) {
        if (!(Test-Path -LiteralPath "$dest/bin/$prefix$tool.exe" -PathType Leaf)) {
            throw "Incomplete installation. Inspect $dest before retrying."
        }
    }
    if (!(Test-Path -LiteralPath "$dest/bin/libzstd.dll" -PathType Leaf)) { throw "Missing libzstd.dll in $dest/bin" }
    Write-Host "Already installed in $dest\bin"
    return
}

$stage = Join-Path $root ('.setup-' + [guid]::NewGuid().ToString('N').Substring(0,10))
function Get-VerifiedPackage([string]$Id, [string]$Hash) {
    $name = "mingw-w64-ucrt-x86_64-$Id-any.pkg.tar.zst"
    # Keep the temporary path short for Windows PowerShell 5.1.
    $file = Join-Path $stage (($Id -split '-')[0] + '.tar.zst')
    if ($PackageDir) {
        Copy-Item -LiteralPath (Join-Path $PackageDir $name) -Destination $file
    } else {
        Write-Host "Downloading $name"
        Invoke-WebRequest -UseBasicParsing -Uri "https://repo.msys2.org/mingw/ucrt64/$name" -OutFile $file
    }
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $Hash) { throw "SHA256 mismatch for $name" }
    return $file
}

New-Item -ItemType Directory -Path $stage | Out-Null
try {
    $utils = Get-VerifiedPackage 'riscv64-unknown-elf-binutils-2.47-1' '54F0B301635B8F3978F7DBB84B61171583B1449D10FF5E07C7AAF043E017B50B'
    $zstd = Get-VerifiedPackage 'zstd-1.6.0-1' 'D3595D9EA9F2F8DC40C497C7386A4A666479833D9B46CC3A4EA8B70CF524E0E5'
    $members = $tools | ForEach-Object { "ucrt64/bin/$prefix$_.exe" }
    tar.exe -xf $utils -C $stage --strip-components 1 @members
    if ($LASTEXITCODE) { throw 'Extraction failed. Check that tar.exe supports zstd.' }
    tar.exe -xf $zstd -C $stage --strip-components 1 ucrt64/bin/libzstd.dll ucrt64/share/licenses/zstd/LICENSE
    if ($LASTEXITCODE) { throw 'Could not extract libzstd.' }
    # ld.exe is a hard link in the archive. A copy works on non-NTFS drives too.
    Copy-Item -LiteralPath "$stage/bin/${prefix}ld.bfd.exe" -Destination "$stage/bin/${prefix}ld.exe"
    Remove-Item -LiteralPath $utils,$zstd
    if ((Split-Path -Parent $stage) -ne $root -or (Split-Path -Parent $dest) -ne $root) {
        throw 'Unexpected tool directory'
    }
    [IO.Directory]::Move($stage, $dest)
    Write-Host "Installed in $dest\bin"
} finally {
    if ((Test-Path -LiteralPath $stage) -and (Split-Path -Parent $stage) -eq $root -and
        (Split-Path -Leaf $stage) -match '^\.setup-[0-9a-f]{10}$') {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
