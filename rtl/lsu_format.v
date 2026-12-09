`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 20:44:47
// Design Name: 
// Module Name: datapath
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


`include "cpu_defs.vh"

module lsu_format (
    input  wire [31:0] store_data,    // 来自B_tmp的待写数据；SB/SH/SW分别使用低8/16/32位
    input  wire [31:0] read_word,     // 来自MDR的完整32位读结果
    input  wire [1:0]  addr_low,      // 原始有效地址ALUOut的低两位，表示字内字节偏移

    input  wire [`CPU_MEM_SIZE_W-1:0] mem_size, // 访问宽度：字节、半字或字
    input  wire        load_unsigned, // 读扩展方式：1补零；0复制符号位
    input  wire        write_en,     // 写使能：为0时关闭全部字节写通道

    output reg  [31:0] load_result,   // 选取并扩展后的读数据，供寄存器写回
    output reg  [31:0] store_word,    // 移到目标字节位置的写数据
    output reg  [3:0]  store_mask     // 每位控制一个字节；第0位对应数据[7:0]
);

    wire [4:0]  shift_amt;
    wire [31:0] shifted_read;

    // 每字节有8位：在字节偏移右侧补3个0，得到0、8、16、24位的移位量。
    assign shift_amt = {addr_low, 3'b000};

    // 将目标字节或半字右移到低位，统一从[7:0]或[15:0]取出。
    assign shifted_read = read_word >> shift_amt;

    always @(*) begin
        // 先给所有输出默认值，确保组合逻辑赋值完整，避免产生锁存器。
        load_result = 32'd0;
        store_word  = 32'd0;
        store_mask  = 4'b0000;

        case (mem_size)

            `CPU_MEM_BYTE: begin
                // LB复制所选字节的符号位bit7；LBU在高24位补0。
                load_result = load_unsigned
                            ? {24'd0, shifted_read[7:0]}
                            : {{24{shifted_read[7]}},
                               shifted_read[7:0]};

                // SB仅取待写数据的低8位，再左移到目标字节通道。
                store_word = {24'd0, store_data[7:0]}
                           << shift_amt;

                // 掩码的每一位代表一个字节，因此只需左移字节偏移量。
                store_mask = 4'b0001 << addr_low;
            end

            `CPU_MEM_HALF: begin
                // 半字要求2字节对齐，合法的字内起始偏移为0或2。
                // 未对齐时保留默认输出；控制器负责报告异常并阻止访存。
                if (!addr_low[0]) begin

                    // LH复制所选半字的符号位bit15；LHU在高16位补0。
                    load_result = load_unsigned
                                ? {16'd0, shifted_read[15:0]}
                                : {{16{shifted_read[15]}}, shifted_read[15:0]};

                    // SH仅取待写数据的低16位，并移到目标位置。
                    store_word = {16'd0, store_data[15:0]} << shift_amt;

                    // 连续两个1允许更新两个字节：偏移0为0011，偏移2为1100。
                    store_mask = 4'b0011 << addr_low;

                end
            end

            `CPU_MEM_WORD: begin
                // 字要求4字节对齐，合法的字内起始偏移仅为0。
                // LW/SW直接使用完整的32位数据，SW选中全部4个字节。
                if (addr_low == 2'b00) begin
                    load_result = read_word;
                    store_word  = store_data;
                    store_mask  = 4'b1111;
                end
            end

            default: begin
                // 未定义的访问宽度保持默认值，不允许写入任何字节。
            end

        endcase

        // 读操作及空闲期间必须关闭写掩码，避免改写RAM。
        // 这里只关闭写掩码，读结果仍需供后续写回阶段使用。
        if (!write_en)
            store_mask = 4'b0000;
    end

endmodule
