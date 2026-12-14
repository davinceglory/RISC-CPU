# RV32I 演示程序

在仓库根目录打开 PowerShell。Windows x64 需要能运行 Python 3 和支持 zstd 的 tar.exe。可用 `python --version` 和 `tar.exe --version` 检查。

## 第一次使用

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\setup_riscv.ps1
```

脚本从 MSYS2 下载固定版本的 [RISC-V GNU Binutils](https://packages.msys2.org/packages/mingw-w64-ucrt-x86_64-riscv64-unknown-elf-binutils) 与 [zstd](https://packages.msys2.org/packages/mingw-w64-ucrt-x86_64-zstd)，核对 SHA-256 后解压到当前用户的 `%LOCALAPPDATA%\RISC-CPU\binutils-2.47-1`。不需要修改系统 PATH。执行策略只影响这次启动的 PowerShell。

离线时将两份原始压缩包放进同一个目录，再给上面的命令追加 `-PackageDir "存放压缩包的目录"`。已有同前缀工具的同学也可跳过安装，在当前 PowerShell 里把 `$env:RISCV_BIN` 设为含有 `riscv64-unknown-elf-as.exe` 等文件的 bin 目录。

## 生成指令 ROM

```powershell
.\tools\build.cmd main
.\tools\build.cmd plus_one
```

| 源程序 | 生成文件 | 输入 12AB 对应的 LED 和数码管 |
|---|---|---|
| `sw/main.S` | `sw/build/main/program.mem`，10 行 | 12AB 和 12AB |
| `sw/plus_one.S` | `sw/build/plus_one/program.mem`，11 行 | 12AB 和 12AC |

新程序可以放入 `sw/demo.S` 并执行 `.\tools\build.cmd demo`。成功时脚本打印 OK，另有 `main.dis` 可核对地址及指令。每次构建只更新对应的本地输出目录。若构建失败，先解决错误，勿使用旧文件。

`link.ld` 把入口放在 0，ROM 大小为 16 KiB。直接调用 GNU as 汇编 RV32I，链接后提取 ROM 的机器码，每四个小端字节转换成一行八位十六进制文本。当前只生成 ROM，RAM 可在执行时读写。程序暂不包含需要单独加载的 .data 或 .bss 段。

## 仿真和下载

- 仓库的 `images/program.mem` 是默认回显程序，`sim/tb_board.sv` 按原值检查。加一版在仿真时要相应修改数码管预期值和段码。`sim/tb_soc.sv` 会自己改写 ROM。
- Vivado 中右键工程使用的 `program.mem` 查看文件位置。备份后用目标镜像替换该文件。若它与仓库中的文件路径不同，两者不会自动同步。无需提交整个 Vivado 工程缓存。
- 保存工程，在 Design Runs 中右键 `synth_1`，选择 Reset Run(s)，确认清除其下游实现结果，再执行 Generate Bitstream。检查综合和实现都已重新运行，然后在 Hardware Manager 的 Program Device 对话框选新生成的 .bit。保留旧版时请先将旧 .bit 另存。
- SW15 拨低运行，SW14 到 SW0 是数据输入。全拨低时回显版显示 0000，加一版显示 0001。
