/* 对应 cpu_defs.vh 的复位地址和 imem_rom.v 的 4096 个字。 */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    ROM (rx)  : ORIGIN = 0x00000000, LENGTH = 16K
    RAM (rw)  : ORIGIN = 0x10000000, LENGTH = 16K
}

SECTIONS
{
    .text :
    {
        *(.text .text.*)
        *(.rodata .rodata.*)
        . = ALIGN(4);
    } > ROM

    /* 本练习只生成 ROM 镜像。避免静默丢弃需要初始化的 RAM 数据。 */
    .data : { *(.data .data.* .sdata .sdata.*) } > RAM
    .bss (NOLOAD) : { *(.bss .bss.* .sbss .sbss.*) *(COMMON) } > RAM

    ASSERT(_start == ORIGIN(ROM), "The first instruction must be at PC=0")
    ASSERT(SIZEOF(.data) == 0 && SIZEOF(.bss) == 0, "ROM-only demo: RAM sections need separate initialization")
}
