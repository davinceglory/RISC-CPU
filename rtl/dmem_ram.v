`timescale 1ns / 1ps

module dmem_ram (
    input clk,
    input rst_n,
    input [31:0] addr,
    input [31:0] wdata,
    input [3:0] wstrb, // write strobe 字节写使能, 来自LSU
    input dmem_valid,
    input dmem_write,
    output reg [31:0] rdata,
    output reg dmem_ready,
    output reg dmem_error
    );

    localparam RAM_BASE = 32'h1000_0000;
    localparam RAM_LAST = 32'h1000_3FFF;
    
    reg [31:0] ram [0:4095]; // 16KB
    wire addr_ok = (addr >= RAM_BASE && addr <= RAM_LAST) && (addr[1:0] == 2'd0);

    initial begin
        $readmemh("data.mem", ram);
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            rdata <= 32'b0;
            dmem_ready <= 1'b0;
            dmem_error <= 1'b0;
        end else if (dmem_ready) begin
            // 只在成功握手的上升沿产生写入。
            if (dmem_valid && dmem_write && !dmem_error) begin
                if (wstrb[0]) ram[addr[13:2]][7:0] <= wdata[7:0];
                if (wstrb[1]) ram[addr[13:2]][15:8] <= wdata[15:8];
                if (wstrb[2]) ram[addr[13:2]][23:16] <= wdata[23:16];
                if (wstrb[3]) ram[addr[13:2]][31:24] <= wdata[31:24];
            end
            dmem_ready <= 1'b0;
            dmem_error <= 1'b0;
        end else if (dmem_valid) begin
            if (!dmem_write) begin
                rdata <= addr_ok ? ram[addr[13:2]] : 32'd0;
            end
            dmem_ready <= 1'b1;
            dmem_error <= ~addr_ok;
        end
    end

endmodule