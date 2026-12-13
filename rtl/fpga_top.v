`timescale 1ns / 1ps

module fpga_top #(
    parameter integer DEBOUNCE_CYCLES = 250000, // 25 MHz 下按键稳定 10 ms
    parameter integer SCAN_CYCLES = 6250        // 四位扫描一轮 1 ms
    )(
    input clk,
    input [15:0] sw,
    input [4:0] key, // key[0] 至 key[4] 依次为左、右、上、下、中
    output [15:0] led,
    output reg [6:0] seg,
    output reg [3:0] an,
    output dp
    );

    // Basys 3 板载 100 MHz，经 7 系列 MMCM 和全局时钟缓冲得到 25 MHz。
    wire clk_fb, clk_fb_buf, clk_out, cpu_clk, locked;

    MMCME2_BASE #(
        .CLKIN1_PERIOD    (10.0),
        .DIVCLK_DIVIDE    (1),
        .CLKFBOUT_MULT_F  (10.0),
        .CLKOUT0_DIVIDE_F (40.0)
    ) u_mmcm (
        .CLKIN1   (clk),
        .CLKFBIN  (clk_fb_buf),
        .CLKFBOUT (clk_fb),
        .CLKFBOUTB(),
        .CLKOUT0  (clk_out),
        .CLKOUT0B (),
        .CLKOUT1  (),
        .CLKOUT1B (),
        .CLKOUT2  (),
        .CLKOUT2B (),
        .CLKOUT3  (),
        .CLKOUT3B (),
        .CLKOUT4  (),
        .CLKOUT5  (),
        .CLKOUT6  (),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (1'b0)
    );

    BUFG u_clk_fb  (.I(clk_fb),  .O(clk_fb_buf));
    BUFG u_cpu_clk (.I(clk_out), .O(cpu_clk));

    // SW15 拨高复位，时钟锁定且开关释放后再同步启动 CPU。
    wire reset_req = sw[15] || !locked;
    (* ASYNC_REG = "TRUE" *) reg [2:0] rst_sync = 3'b000;
    reg rst_n = 1'b0;

    always @(posedge cpu_clk or posedge reset_req) begin
        if (reset_req)
            rst_sync <= 3'b000;
        else
            rst_sync <= {rst_sync[1:0], 1'b1};
    end

    // 送往 CPU 和 BRAM 的复位只在时钟上升沿变化，避免异步切换写使能。
    always @(posedge cpu_clk) begin
        rst_n <= rst_sync[2];
    end

    (* ASYNC_REG = "TRUE" *) reg [14:0] sw_meta, sw_sync;
    (* ASYNC_REG = "TRUE" *) reg [4:0] key_meta, key_sync;

    always @(posedge cpu_clk) begin
        if (!rst_n) begin
            sw_meta  <= 15'd0;
            sw_sync  <= 15'd0;
            key_meta <= 5'd0;
            key_sync <= 5'd0;
        end else begin
            sw_meta  <= sw[14:0];
            sw_sync  <= sw_meta;
            key_meta <= key;
            key_sync <= key_meta;
        end
    end

    // 每个按键独立防抖，MMIO 读取稳定电平，软件判断新按下事件。
    localparam KEY_W = (DEBOUNCE_CYCLES > 1) ? $clog2(DEBOUNCE_CYCLES) : 1;
    reg [4:0] key_level;
    reg [KEY_W-1:0] key_count [0:4];
    integer i;

    always @(posedge cpu_clk) begin
        for (i = 0; i < 5; i = i + 1) begin
            if (!rst_n) begin
                key_level[i] <= 1'b0;
                key_count[i] <= 0;
            end else if (key_sync[i] == key_level[i])
                key_count[i] <= 0;
            else if (key_count[i] == DEBOUNCE_CYCLES - 1) begin
                key_level[i] <= key_sync[i];
                key_count[i] <= 0;
            end else
                key_count[i] <= key_count[i] + 1'b1;
        end
    end

    wire [14:0] led_reg;
    wire [15:0] seg_reg;
    wire trap_valid;

    soc_top u_soc_top (
        .clk          (cpu_clk),
        .rst_n        (rst_n),
        .sw_sync      (sw_sync),
        .key_level    (key_level),
        .led_reg      (led_reg),
        .seg_reg      (seg_reg),
        .test_status  (),
        .retire_valid (),
        .retire_pc    (),
        .retire_instr (),
        .trap_valid   (trap_valid),
        .trap_reason  (),
        .trap_pc      (),
        .trap_value   ()
    );

    assign led = rst_n ? {trap_valid, led_reg} : 16'd0;
    assign dp = 1'b1;

    // seg[6:0] = gfedcba，段选和位选均低有效。
    function [6:0] hex_seg;
        input [3:0] digit;
        begin
            case (digit)
                4'h0: hex_seg = 7'b1000000;
                4'h1: hex_seg = 7'b1111001;
                4'h2: hex_seg = 7'b0100100;
                4'h3: hex_seg = 7'b0110000;
                4'h4: hex_seg = 7'b0011001;
                4'h5: hex_seg = 7'b0010010;
                4'h6: hex_seg = 7'b0000010;
                4'h7: hex_seg = 7'b1111000;
                4'h8: hex_seg = 7'b0000000;
                4'h9: hex_seg = 7'b0010000;
                4'hA: hex_seg = 7'b0001000;
                4'hB: hex_seg = 7'b0000011;
                4'hC: hex_seg = 7'b1000110;
                4'hD: hex_seg = 7'b0100001;
                4'hE: hex_seg = 7'b0000110;
                4'hF: hex_seg = 7'b0001110;
                default: hex_seg = 7'b1111111;
            endcase
        end
    endfunction

    // 每轮从最低位开始，一轮使用同一个数值。换位时先熄屏再切换段码。
    localparam SLOT = (SCAN_CYCLES < 3) ? 3 : SCAN_CYCLES;
    reg [$clog2(SLOT)-1:0] scan_count;
    reg [1:0] digit_sel;
    reg [15:0] frame;

    always @(posedge cpu_clk) begin
        if (!rst_n) begin
            scan_count <= 0;
            digit_sel  <= 2'd0;
            frame      <= 16'd0;
            seg        <= 7'b1111111;
            an         <= 4'b1111;
        end else if (scan_count == SLOT - 1) begin
            scan_count <= 0;
            digit_sel  <= digit_sel + 1'b1;
            an         <= 4'b1111;
        end else begin
            scan_count <= scan_count + 1'b1;
            if (scan_count == 0) begin
                case (digit_sel)
                    2'd0: begin
                        frame <= seg_reg;
                        seg   <= hex_seg(seg_reg[3:0]);
                    end
                    2'd1: seg <= hex_seg(frame[7:4]);
                    2'd2: seg <= hex_seg(frame[11:8]);
                    2'd3: seg <= hex_seg(frame[15:12]);
                endcase
            end else if (scan_count == 1)
                an <= ~(4'b0001 << digit_sel);
        end
    end

endmodule
