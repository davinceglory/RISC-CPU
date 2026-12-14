# Run from PowerShell with the Vivado tools on PATH.
param([string]$Top)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bin = Split-Path -Parent (Get-Command xvlog.bat).Source
$glbl = Join-Path (Split-Path -Parent $bin) 'data/verilog/src/glbl.v'
$benches = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'tb_*.sv' -File | Sort-Object Name)
if ($Top) {
    $benches = @($benches | Where-Object { $_.BaseName -eq $Top })
}
if (!$benches.Count) { throw "No matching testbench: $Top" }

# Keep simulator output and the two sets of identically named images out of the source tree.
$work = Join-Path $env:TEMP ('risc-cpu-xsim-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
Write-Host "XSim work directory: $work"
Push-Location -LiteralPath $work
try {
    $rtl = Get-ChildItem -LiteralPath "$root/rtl" -File -Filter '*.v'
    Copy-Item -LiteralPath $rtl.FullName -Destination $work
    Copy-Item -LiteralPath "$root/rtl/cpu_defs.vh" -Destination $work
    Copy-Item -LiteralPath $benches.FullName -Destination $work
    $sources = @($rtl.Name)
    if ($benches.BaseName -contains 'tb_board') {
        Copy-Item -LiteralPath $glbl -Destination $work
        $sources += 'glbl.v'
    }

    & "$bin/xvlog.bat" --nolog @sources
    if ($LASTEXITCODE) { throw 'RTL compilation failed' }
    $tests = @($benches.Name)
    & "$bin/xvlog.bat" --nolog -sv @tests
    if ($LASTEXITCODE) { throw 'Testbench compilation failed' }

    foreach ($bench in $benches) {
        $name = $bench.BaseName
        $images = if ($name -eq 'tb_memory') { "$PSScriptRoot/fixtures/memory" } else { "$root/images" }
        Copy-Item -LiteralPath "$images/program.mem","$images/data.mem" -Destination $work -Force
        $options = @('--nolog', '-s', $name, "work.$name")
        if ($name -eq 'tb_board') {
            $options += @('work.glbl', '-L', 'unisims_ver', '-L', 'unimacro_ver', '-L', 'secureip')
        }
        Write-Host "Running $name"
        & "$bin/xelab.bat" @options
        if ($LASTEXITCODE) { throw "Elaboration failed: $name" }
        $log = & "$bin/xsim.bat" $name -runall -onerror quit -nolog
        $log | Set-Content -LiteralPath "$name.log" -Encoding UTF8
        if ($LASTEXITCODE -or !($log -match '^PASS') -or ($log -match '^(Fatal|ERROR)')) {
            $log | Select-Object -Last 20 | Write-Host
            throw "Simulation failed: $name"
        }
        $log | Where-Object { $_ -match '^PASS' } | Write-Host
    }
    Write-Host "PASS $($benches.Count) testbench(es)"
} finally {
    Pop-Location
}
