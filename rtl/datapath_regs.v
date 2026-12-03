`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/02 20:43:13
// Design Name: 
// Module Name: datapath_regs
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


module datapath_regs #(
    parameter [31:0] RESET_PC = 32'h00000000
)(
    input wire clk,
    input wire rst_n,

    // 来自控制器的寄存器写使能。
    input wire pc_we,
    input wire ir_we,
    input wire ab_we,
    input wire aluout_we,
    input wire mdr_we,

    // 来自选择器、存储器和组合运算模块的数据。
    input wire [31:0] pc_next,
    input wire [31:0] imem_rdata,
    input wire [31:0] rf_rdata1,
    input wire [31:0] rf_rdata2,
    input wire [31:0] alu_result,
    input wire [31:0] dmem_rdata,

    output reg [31:0] pc,
    output reg [31:0] ir,
    output reg [31:0] ir_pc,
    output reg [31:0] a_tmp,
    output reg [31:0] b_tmp,
    output reg [31:0] aluout,
    output reg [31:0] mdr
);

    always @(posedge clk) begin
        if (!rst_n) begin
            pc     <= RESET_PC;
            ir     <= 32'd0;
            ir_pc  <= 32'd0;
            a_tmp  <= 32'd0;
            b_tmp  <= 32'd0;
            aluout <= 32'd0;
            mdr    <= 32'd0;
        end
        else begin
            // pc_we有效时，将pc_next保存到pc。
            if(pc_we) begin
                pc <= pc_next;
            end

            // ir_we有效时，同时保存指令和它对应的地址。
            if(ir_we) begin
                ir <= imem_rdata;
                ir_pc <= pc;
            end

            // 保存两个源操作数，供后续阶段使用。
            if (ab_we) begin
                a_tmp <= rf_rdata1;
                b_tmp <= rf_rdata2;
            end

            // 保存ALU结果；关闭使能时保持。
            if (aluout_we)
                aluout <= alu_result;

            // 控制器在成功读访问完成时允许捕获。
            // 等待期间mdr_we为0，保留原值。
            if (mdr_we)
                mdr <= dmem_rdata;
        end
    end

endmodule
