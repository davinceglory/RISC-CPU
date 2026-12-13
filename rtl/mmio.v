`timescale 1ns / 1ps

module mmio (
    input clk,
    input rst_n,

    input [31:0] addr,
    input [31:0] wdata,
    input [3:0] wstrb,
    input mmio_valid,
    input dmem_write,

    output reg [31:0] mmio_rdata,
    output reg mmio_ready,
    output reg mmio_error,

    input [14:0] sw_sync,
    input [4:0] key_level,
    output reg [14:0] led_reg,
    output reg [15:0] seg_reg,
    output reg [31:0] test_status
    );

    localparam [31:0] SW_ADDR     = 32'h4000_0000;
    localparam [31:0] KEY_ADDR    = 32'h4000_0004;
    localparam [31:0] LED_ADDR    = 32'h4000_0008;
    localparam [31:0] SEG_ADDR    = 32'h4000_000C;
    localparam [31:0] STATUS_ADDR = 32'h4000_0010;

    always @(posedge clk) begin
        if (!rst_n) begin
            mmio_rdata  <= 32'd0;
            mmio_ready  <= 1'b0;
            mmio_error  <= 1'b0;
            led_reg     <= 15'd0;
            seg_reg     <= 16'd0;
            test_status <= 32'd0;
        end else if (mmio_ready) begin
            // 请求保持到握手沿，只有成功的写请求才更新一次寄存器。
            if (mmio_valid && dmem_write && !mmio_error) begin
                case (addr)
                    LED_ADDR: begin
                        if (wstrb[0]) led_reg[7:0]  <= wdata[7:0];
                        if (wstrb[1]) led_reg[14:8] <= wdata[14:8];
                    end
                    SEG_ADDR: begin
                        if (wstrb[0]) seg_reg[7:0]  <= wdata[7:0];
                        if (wstrb[1]) seg_reg[15:8] <= wdata[15:8];
                    end
                    STATUS_ADDR: begin
                        if (wstrb[0]) test_status[7:0]   <= wdata[7:0];
                        if (wstrb[1]) test_status[15:8]  <= wdata[15:8];
                        if (wstrb[2]) test_status[23:16] <= wdata[23:16];
                        if (wstrb[3]) test_status[31:24] <= wdata[31:24];
                    end
                    default: begin end
                endcase
            end
            mmio_ready <= 1'b0;
            mmio_error <= 1'b0;
        end else if (mmio_valid) begin
            mmio_ready <= 1'b1;
            mmio_error <= 1'b0;

            // 读操作锁存整个字，由 lsu_format 取出所需的字节或半字。
            case (addr)
                SW_ADDR: begin
                    mmio_rdata <= {17'd0, sw_sync};
                    mmio_error <= dmem_write;
                end
                KEY_ADDR: begin
                    mmio_rdata <= {27'd0, key_level};
                    mmio_error <= dmem_write;
                end
                LED_ADDR:    mmio_rdata <= {17'd0, led_reg};
                SEG_ADDR:    mmio_rdata <= {16'd0, seg_reg};
                STATUS_ADDR: mmio_rdata <= test_status;
                default: begin
                    mmio_rdata <= 32'd0;
                    mmio_error <= 1'b1;
                end
            endcase
        end
    end

endmodule
