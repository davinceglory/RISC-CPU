`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 16:57:30
// Design Name: 
// Module Name: imm_gen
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
module imm_gen (
    input  wire [31:0] instr,
    input  wire [2:0]  imm_sel,

    output reg  [31:0] imm
);

    // 模块内部选择编码，需与译码器保持一致。
    // 引用共享定义，避免双方各自维护一套编号。
    localparam [2:0] IMM_I = `CPU_IMM_I;
    localparam [2:0] IMM_S = `CPU_IMM_S;
    localparam [2:0] IMM_B = `CPU_IMM_B;
    localparam [2:0] IMM_U = `CPU_IMM_U;
    localparam [2:0] IMM_J = `CPU_IMM_J;

    always @(*) begin
        // 所有组合路径均有赋值，避免产生锁存器。
        imm = 32'd0;

        case (imm_sel)
            IMM_I: begin
                // 20位符号扩展 + 12位立即数。
                imm = {{20{instr[31]}}, instr[31:20]};
            end

            IMM_S: begin
                imm = {{20{instr[31]}},{instr[31:25]},{instr[11:7]}};
            end

            IMM_B: begin
                imm = {{20{instr[31]}},{instr[7]},{instr[30:25]},{instr[11:8]},1'b0};
            end

            IMM_U: begin
                imm = {{instr[31:12]},12'b0};
            end

            IMM_J: begin
                imm = {{12{instr[31]}},{instr[19:12]},{instr[20]},{instr[30:21]},1'b0};
            end

            default: begin
                imm = 32'd0;
            end
        endcase
    end

endmodule