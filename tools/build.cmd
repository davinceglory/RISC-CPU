@echo off
setlocal
pushd "%~dp0.." || exit /b 1
set "DEMO=%~n1"
if not defined DEMO set "DEMO=main"
set "P=%LOCALAPPDATA%\RISC-CPU\binutils-2.47-1\bin\riscv64-unknown-elf-"
if defined RISCV_BIN set "P=%RISCV_BIN%\riscv64-unknown-elf-"
if not exist "%P%as.exe" (
    echo Run tools\setup_riscv.ps1 first or set RISCV_BIN to the directory containing the tools.
    goto fail
)
if not exist "sw\%DEMO%.S" (
    echo Usage: tools\build.cmd [main or plus_one or another file name without .S]
    goto fail
)
set "OUT=sw\build\%DEMO%"
if not exist "%OUT%" mkdir "%OUT%" || goto fail

echo [1/4] Assemble sw\%DEMO%.S
"%P%as.exe" -march=rv32i -mabi=ilp32 -mno-relax --fatal-warnings "sw\%DEMO%.S" -o "%OUT%\main.o" || goto fail
echo [2/4] Link for reset PC = 0
"%P%ld.exe" -m elf32lriscv --no-relax -T sw\link.ld "%OUT%\main.o" -o "%OUT%\main.elf" || goto fail
"%P%objdump.exe" -d -M numeric,no-aliases "%OUT%\main.elf" > "%OUT%\main.dis" || goto fail
echo [3/4] Extract ROM bytes
"%P%objcopy.exe" -O binary -j .text "%OUT%\main.elf" "%OUT%\main.bin" || goto fail
echo [4/4] Convert little-endian bytes to 32-bit words
python -E tools\bin2mem.py "%OUT%\main.bin" "%OUT%\program.mem" || goto fail
echo OK: %OUT%\program.mem
echo The Git and Vivado images were not changed.
popd
exit /b 0

:fail
echo FAILED. Do not use an earlier build.
popd
exit /b 1
