# Basys 3 开关回显，数码管显示输入加一。程序入口的字节地址为 0。
# SW15 是复位开关，SW14 到 SW0 才是输入数据。
    .section .text
    .globl _start
_start:
    lui  x1, 0x40000       # x1 = 0x40000000，外设基地址
    lui  x3, 0x10000       # x3 = 0x10000000，RAM 基地址

loop:
    lw   x2,  0(x1)        # 读取 15 个开关
    sw   x2,  0(x3)        # 写入 RAM 第一个字
    lw   x4,  0(x3)        # 从 RAM 读回
    sw   x4,  8(x1)        # 更新 LED
    addi x6, x4, 1         # 只对数码管的显示值加一
    sw   x6, 12(x1)        # 更新 4 位数码管
    lw   x5,  4(x1)        # 读取 5 个按键
    sw   x5, 16(x1)        # 更新 TEST_STATUS
    jal  x0, loop          # 跳回 loop，不保留返回地址
