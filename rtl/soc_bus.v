`timescale 1ns / 1ps

module soc_bus (
    input [31:0] dmem_addr,
    input dmem_valid,
    input dmem_write,
    output [31:0] dmem_rdata,
    output dmem_ready,
    output dmem_error,

    output rom_data_valid,
    input [31:0] rom_data_rdata,
    input rom_data_ready,
    input rom_data_error,

    output ram_valid,
    input [31:0] ram_rdata,
    input ram_ready,
    input ram_error,

    output mmio_valid,
    input [31:0] mmio_rdata,
    input mmio_ready,
    input mmio_error
    );

    localparam [31:0] ROM_LAST    = 32'h0000_3FFF;
    localparam [31:0] RAM_BASE    = 32'h1000_0000;
    localparam [31:0] RAM_LAST    = 32'h1000_3FFF;
    localparam [31:0] SW_ADDR     = 32'h4000_0000;
    localparam [31:0] KEY_ADDR    = 32'h4000_0004;
    localparam [31:0] LED_ADDR    = 32'h4000_0008;
    localparam [31:0] SEG_ADDR    = 32'h4000_000C;
    localparam [31:0] STATUS_ADDR = 32'h4000_0010;

    // datapath 已经把字节偏移转换为 wstrb，总线只接收字对齐地址。
    wire aligned = (dmem_addr[1:0] == 2'b00);
    wire rom_hit = (dmem_addr <= ROM_LAST);
    wire ram_hit = (dmem_addr >= RAM_BASE) && (dmem_addr <= RAM_LAST);
    wire mmio_ro = (dmem_addr == SW_ADDR) || (dmem_addr == KEY_ADDR);
    wire mmio_rw = (dmem_addr == LED_ADDR) || (dmem_addr == SEG_ADDR) ||
                   (dmem_addr == STATUS_ADDR);

    assign rom_data_valid = dmem_valid && aligned && rom_hit && !dmem_write;
    assign ram_valid      = dmem_valid && aligned && ram_hit;
    assign mmio_valid     = dmem_valid && aligned && (mmio_rw || (mmio_ro && !dmem_write));

    // 未映射地址和只读写请求直接返回错误，不向任何设备发请求。
    wire bad_access = dmem_valid && !(rom_data_valid || ram_valid || mmio_valid);

    assign dmem_ready = bad_access || (rom_data_valid && rom_data_ready) ||
                        (ram_valid && ram_ready) || (mmio_valid && mmio_ready);
    assign dmem_error = bad_access || (rom_data_valid && rom_data_ready && rom_data_error) ||
                        (ram_valid && ram_ready && ram_error) ||
                        (mmio_valid && mmio_ready && mmio_error);

    assign dmem_rdata = rom_data_valid ? rom_data_rdata :
                        ram_valid      ? ram_rdata :
                        mmio_valid     ? mmio_rdata : 32'd0;

endmodule
