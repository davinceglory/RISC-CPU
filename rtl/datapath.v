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

module datapath #(
    parameter [31:0] RESET_PC = 32'h00000000
)(
    input wire clk,
    input wire rst_n,

    // 控制器提供的寄存器写使能。
    input wire pc_we, ir_we, ab_we,
    input wire aluout_we, mdr_we, reg_we,

    // 译码器、控制器提供的选择信号。
    input wire [1:0] alu_a_sel,
    input wire       alu_b_sel,
    input wire [1:0] wb_sel, pc_sel,
    input wire [3:0] alu_op,
    input wire [2:0] imm_sel,

    // 寄存器编号由译码器提供。
    input wire [4:0] rs1, rs2, rd,

    // 存储器返回的数据，由对应写使能决定捕获时机。
    input wire [31:0] imem_rdata,
    input wire [31:0] dmem_rdata,
    
    // 控制器提供的访存方向：1写，0读。
    input wire dmem_write,
    input wire [`CPU_MEM_SIZE_W-1:0] mem_size,
    input wire load_unsigned,

    // 输出内部保存状态，供取指、访存、控制和调试使用。
    output wire [31:0] pc, ir, ir_pc,
    output wire [31:0] a_tmp, b_tmp, aluout, mdr,

    // 数据访存接口。
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire [3:0]  dmem_wstrb,
    
    output wire cmp_eq, cmp_lt, cmp_ltu
);

    wire [31:0] rf_rdata1, rf_rdata2;
    wire [31:0] imm;
    wire [31:0] alu_result;
    wire [31:0] ir_pc_plus4;
    wire [31:0] load_result;

    // 由组合逻辑赋值，综合为选择器。
    reg  [31:0] alu_a;
    wire [31:0] alu_b;
    reg  [31:0] rf_wdata;
    reg  [31:0] pc_next;

    // 专用加法路径，供顺序执行和跳转返回地址使用。
    assign ir_pc_plus4 = ir_pc + 32'd4;

    // 总线地址按字对齐，字节位置由LSU处理。
    assign dmem_addr = {aluout[31:2], 2'b00};

    lsu_format u_lsu_format (
        .store_data    (b_tmp),
        .read_word     (mdr),
        .addr_low      (aluout[1:0]),
        .mem_size      (mem_size),
        .load_unsigned (load_unsigned),
        .write_en      (dmem_write),

        .load_result   (load_result),
        .store_word    (dmem_wdata),
        .store_mask    (dmem_wstrb)
    );

    // 通用寄存器堆：读取两个源寄存器，写回一个目标寄存器。
    regfile u_regfile (
        .clk    (clk),
        .rst_n  (rst_n),
        .reg_we (reg_we),
        .rd     (rd),
        .wdata  (rf_wdata),
        .rs1    (rs1),
        .rs2    (rs2),
        .rdata1 (rf_rdata1),
        .rdata2 (rf_rdata2)
    );

    // 从已经保存的当前指令中生成立即数。
    imm_gen u_imm_gen (
        .instr   (ir),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    // ALU接收经过选择器选择的两个输入。
    alu u_alu (
        .alu_a      (alu_a),
        .alu_b      (alu_b),
        .alu_op     (alu_op),
        .alu_result (alu_result)
    );

    // 比较源操作数，与ALU的输入选择相互独立。
    branch_cmp u_branch_cmp (
        .a       (a_tmp),
        .b       (b_tmp),
        .cmp_eq  (cmp_eq),
        .cmp_lt  (cmp_lt),
        .cmp_ltu (cmp_ltu)
    );

    // 保存各执行阶段之间需要保留的数据。
    datapath_regs #(
        .RESET_PC (RESET_PC)
    ) u_regs (
        .clk        (clk),
        .rst_n      (rst_n),
        .pc_we      (pc_we),
        .ir_we      (ir_we),
        .ab_we      (ab_we),
        .aluout_we  (aluout_we),
        .mdr_we     (mdr_we),
        .pc_next    (pc_next),
        .imem_rdata (imem_rdata),
        .rf_rdata1  (rf_rdata1),
        .rf_rdata2  (rf_rdata2),
        .alu_result (alu_result),
        .dmem_rdata (dmem_rdata),
        .pc         (pc),
        .ir         (ir),
        .ir_pc      (ir_pc),
        .a_tmp      (a_tmp),
        .b_tmp      (b_tmp),
        .aluout     (aluout),
        .mdr        (mdr)
    );

    // ALU输入A选择器
    always @(*) begin
        alu_a = 32'd0;

        case (alu_a_sel)
            2'b00: alu_a = a_tmp;
            2'b01: alu_a = ir_pc;
            2'b10: alu_a = 32'd0;
            default: alu_a = 32'd0;
        endcase
    end

    // alu_b_sel=0选择b_tmp，=1选择imm。
    assign alu_b = alu_b_sel ? imm : b_tmp;

    // 写回选择器
    always @(*) begin
        rf_wdata = 32'd0;

        case (wb_sel)
            2'b00: rf_wdata = aluout;
            2'b01: rf_wdata = load_result;
            2'b10: rf_wdata = ir_pc + 4;
            default: rf_wdata = 32'd0;
        endcase
    end

    // 下一PC选择器
    always @(*) begin
        pc_next = pc;

        case (pc_sel)
            // 在这里补写00、01、10分支。
            // 清除bit0时，需要保留其余31位。
            2'b00: pc_next = ir_pc + 4;
            2'b01: pc_next = aluout;
            2'b10: pc_next = {{aluout[31:1]},1'b0};
            default: pc_next = pc;
        endcase
    end

endmodule
