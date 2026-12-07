`timescale 1ns / 1ps

module imem_rom (
    input clk,
    input rst_n,
    input [31:0] addr,
    input imem_valid,
    output reg [31:0] ir,
    output reg imem_ready,
    output reg imem_error
    );

    reg [31:0] rom [0:4095]; // 16KB
    wire addr_ok = (addr[31:14] == 18'd0) && (addr[1:0] == 2'd0);

    initial begin
        $readmemh("program.mem", rom);
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            ir <= 32'b0;
            imem_ready <= 1'b0;
            imem_error <= 1'b0;
        end else if (imem_ready) begin
                imem_ready <= 1'b0;
                imem_error <= 1'b0;
        end else if (imem_valid) begin // 接收取指请求，准备指令和错误状态
                ir <= addr_ok ? rom[addr[13:2]] : 32'd0;
                imem_ready <= 1'b1; // 指令或错误已就绪，下一上升沿握手
                imem_error <= ~addr_ok; // 控制器在 imem_valid && imem_ready 时检查
        end
    end

endmodule