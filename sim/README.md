# RV32I 仿真

在 Windows PowerShell 中进入仓库根目录，确认能找到 Vivado 的 `xvlog.bat`、`xelab.bat` 和 `xsim.bat`。以下脚本使用 XSim，已按 Vivado 2019.1 的工具目录组织。

```powershell
# 运行全部测试
.\sim\run_xsim.ps1

# 或指定一个测试顶层
.\sim\run_xsim.ps1 -Top tb_soc
```

脚本在系统临时目录中编译并打印工作路径。各测试的输出保存在对应的 `tb_*.log` 中。全部通过时最后一行显示 `PASS 8 testbench(es)`。遇到编译错误、测试失败或缺少 PASS 标记，脚本会停止。

| 测试顶层 | 检查内容 |
| --- | --- |
| `tb_decoder` | 40 条 RV32I 代表编码、FENCE 保留字段和 13 个不支持的编码 |
| `tb_controller` | 取指和访存等待、条件分支、跳转链接、正常提交与异常 |
| `tb_datapath` | 连续指令的寄存器依赖、立即数、加载写回与未对齐异常 |
| `tb_memory` | ROM 和 RAM 初值、字节写使能、边界、握手与复位取消写入 |
| `tb_bus` | 地址译码、只读保护、单设备选中和应答选择 |
| `tb_mmio` | 开关与按键读取、外设寄存器读写、字节掩码与复位 |
| `tb_soc` | 分时读 ROM、子字访存、MMIO、10 种异常原因与副作用检查 |
| `tb_board` | 25 MHz 时钟、复位、按键防抖、LED 和数码管。仿真缩短防抖与扫描计数 |

## 在 Vivado 工程中使用

1. 将 `rtl/*.v` 加入 Design Sources，`rtl/cpu_defs.vh` 设为 Verilog Header。把 `rtl` 加入头文件搜索路径。
2. 将 `sim/tb_*.sv` 加入 Simulation Sources，选择需要运行的测试作为仿真顶层。用 Run All 运行到 `$finish`。
3. ROM 和 RAM 通过 `$readmemh` 加载 `program.mem` 和 `data.mem`。运行前按下表选择一组 Memory Files，避免两组同名文件同时生效。命令行脚本会自动选择。

| 用途 | 镜像目录 |
| --- | --- |
| 板级演示、`tb_board` 和 `tb_soc` | [images](../images) |
| 单独运行 `tb_memory` | [fixtures/memory](fixtures/memory) |

板级综合选 `fpga_top`、器件 `xc7a35tcpg236-1`，加载 [Basys 3 引脚约束](../constraints/basys3_risc_cpu.xdc)。演示程序循环读取 SW[14:0]，经 RAM 写到 LED 和四位十六进制数码管，并将按键电平写入 TEST_STATUS。SW15 拨高复位，LED15 指示异常。

`tb_soc` 在仿真中重写 ROM 来运行测试程序，`tb_board` 在演示结束后插入 EBREAK 验证 LED15。两者都不会修改磁盘上的镜像文件。
