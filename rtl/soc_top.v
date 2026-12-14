`timescale 1ns / 1ps
`include "cpu_defs.vh"

module soc_top #(
    parameter [31:0] RESET_PC = `CPU_RESET_PC
    )(
    input clk,
    input rst_n,

    input [14:0] sw_sync,
    input [4:0] key_level,
    output [14:0] led_reg,
    output [15:0] seg_reg,
    output [31:0] test_status,

    output retire_valid,
    output [31:0] retire_pc,
    output [31:0] retire_instr,
    output reg trap_valid,
    output reg [`CPU_TRAP_REASON_W-1:0] trap_reason,
    output reg [31:0] trap_pc,
    output reg [31:0] trap_value
    );

    wire [31:0] imem_addr, imem_rdata;
    wire imem_valid, imem_ready, imem_error;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    wire [3:0] dmem_wstrb;
    wire dmem_valid, dmem_write, dmem_ready, dmem_error;

    // CPU 内部连接。取指成功时，datapath 同时保存 ir 和 ir_pc。
    wire [31:0] pc, ir, ir_pc, aluout;
    wire [4:0] rd, rs1, rs2;
    wire [`CPU_INST_KIND_W-1:0] ir_kind;
    wire [`CPU_ALU_OP_W-1:0] alu_kind;
    wire [`CPU_IMM_SEL_W-1:0] imm_kind;
    wire [`CPU_BR_COND_W-1:0] branch_cond;
    wire [`CPU_MEM_SIZE_W-1:0] mem_size;
    wire load_unsigned;
    wire cmp_eq, cmp_lt, cmp_ltu;

    wire pc_we, ir_we, ab_we, aluout_we, mdr_we, reg_we;
    wire [`CPU_ALU_A_SEL_W-1:0] alu_a_sel;
    wire alu_b_sel;
    wire [`CPU_WB_SEL_W-1:0] wb_sel;
    wire [`CPU_PC_SEL_W-1:0] pc_sel;
    wire trap_set;
    wire [`CPU_TRAP_REASON_W-1:0] trap_reason_next;

    assign imem_addr    = pc;
    assign retire_pc    = ir_pc;
    assign retire_instr = ir;

    decoder u_decoder (
        .ir            (ir),
        .rd            (rd),
        .rs1           (rs1),
        .rs2           (rs2),
        .ir_kind       (ir_kind),
        .alu_kind      (alu_kind),
        .imm_kind      (imm_kind),
        .branch_cond   (branch_cond),
        .mem_size      (mem_size),
        .load_unsigned (load_unsigned)
    );

    controller u_controller (
        .clk              (clk),
        .rst_n            (rst_n),
        .ir_kind          (ir_kind),
        .branch_cond      (branch_cond),
        .mem_size         (mem_size),
        .imem_ready       (imem_ready),
        .imem_error       (imem_error),
        .dmem_ready       (dmem_ready),
        .dmem_error       (dmem_error),
        .cmp_eq           (cmp_eq),
        .cmp_lt           (cmp_lt),
        .cmp_ltu          (cmp_ltu),
        .pc_low           (pc[1:0]),
        .aluout_low       (aluout[1:0]),
        .pc_we            (pc_we),
        .ir_we            (ir_we),
        .ab_we            (ab_we),
        .aluout_we        (aluout_we),
        .reg_we           (reg_we),
        .imem_valid       (imem_valid),
        .dmem_valid       (dmem_valid),
        .dmem_write       (dmem_write),
        .mdr_we           (mdr_we),
        .alu_a_sel        (alu_a_sel),
        .alu_b_sel        (alu_b_sel),
        .wb_sel           (wb_sel),
        .pc_sel           (pc_sel),
        .retire_valid     (retire_valid),
        .trap_set         (trap_set),
        .trap_reason_next (trap_reason_next)
    );

    datapath #(
        .RESET_PC (RESET_PC)
    ) u_datapath (
        .clk           (clk),
        .rst_n         (rst_n),
        .pc_we         (pc_we),
        .ir_we         (ir_we),
        .ab_we         (ab_we),
        .aluout_we     (aluout_we),
        .mdr_we        (mdr_we),
        .reg_we        (reg_we),
        .alu_a_sel     (alu_a_sel),
        .alu_b_sel     (alu_b_sel),
        .wb_sel        (wb_sel),
        .pc_sel        (pc_sel),
        .alu_op        (alu_kind),
        .imm_sel       (imm_kind),
        .rs1           (rs1),
        .rs2           (rs2),
        .rd            (rd),
        .imem_rdata    (imem_rdata),
        .dmem_rdata    (dmem_rdata),
        .dmem_write    (dmem_write),
        .mem_size      (mem_size),
        .load_unsigned (load_unsigned),
        .pc            (pc),
        .ir            (ir),
        .ir_pc         (ir_pc),
        .a_tmp         (),
        .b_tmp         (),
        .aluout        (aluout),
        .mdr           (),
        .dmem_addr     (dmem_addr),
        .dmem_wdata    (dmem_wdata),
        .dmem_wstrb    (dmem_wstrb),
        .cmp_eq        (cmp_eq),
        .cmp_lt        (cmp_lt),
        .cmp_ltu       (cmp_ltu)
    );

    // 锁存首次异常。取指失败时 IR 仍是上一条指令，必须记录当前 PC。
    always @(posedge clk) begin
        if (!rst_n) begin
            trap_valid  <= 1'b0;
            trap_reason <= `CPU_TRAP_NONE;
            trap_pc     <= 32'd0;
            trap_value  <= 32'd0;
        end else if (trap_set && !trap_valid) begin
            trap_valid  <= 1'b1;
            trap_reason <= trap_reason_next;
            trap_pc     <= ir_pc;
            case (trap_reason_next)
                `CPU_TRAP_FETCH_ALIGN, `CPU_TRAP_FETCH_ACCESS: begin
                    trap_pc    <= pc;
                    trap_value <= pc;
                end
                `CPU_TRAP_ILLEGAL_INSTR: trap_value <= ir;
                `CPU_TRAP_TARGET_ALIGN:  trap_value <= (ir_kind == `CPU_INST_JALR) ?
                                                      {aluout[31:1], 1'b0} : aluout;
                `CPU_TRAP_LOAD_ALIGN, `CPU_TRAP_LOAD_ACCESS,
                `CPU_TRAP_STORE_ALIGN, `CPU_TRAP_STORE_ACCESS: trap_value <= aluout;
                default: trap_value <= 32'd0;
            endcase
        end
    end

    // 数据端地址译码与应答选择
    wire rom_data_valid, ram_valid, mmio_valid;
    wire rom_ready, rom_error, ram_ready, ram_error, mmio_ready, mmio_error;
    wire [31:0] rom_rdata, ram_rdata, mmio_rdata;

    soc_bus u_soc_bus (
        .dmem_addr      (dmem_addr),
        .dmem_valid     (dmem_valid),
        .dmem_write     (dmem_write),
        .dmem_rdata     (dmem_rdata),
        .dmem_ready     (dmem_ready),
        .dmem_error     (dmem_error),
        .rom_data_valid (rom_data_valid),
        .rom_data_rdata (rom_rdata),
        .rom_data_ready (rom_ready),
        .rom_data_error (rom_error),
        .ram_valid      (ram_valid),
        .ram_rdata      (ram_rdata),
        .ram_ready      (ram_ready),
        .ram_error      (ram_error),
        .mmio_valid     (mmio_valid),
        .mmio_rdata     (mmio_rdata),
        .mmio_ready     (mmio_ready),
        .mmio_error     (mmio_error)
    );

    // IF 和 MEM 互斥。取指与加载常量分时复用同一份 ROM。
    wire [31:0] rom_addr = rom_data_valid ? dmem_addr : imem_addr;
    wire rom_valid = imem_valid || rom_data_valid;
    assign imem_rdata = rom_rdata;
    assign imem_ready = imem_valid && rom_ready;
    assign imem_error = imem_ready && rom_error;

    imem_rom u_imem_rom (
        .clk        (clk),
        .rst_n      (rst_n),
        .addr       (rom_addr),
        .imem_valid (rom_valid),
        .ir         (rom_rdata),
        .imem_ready (rom_ready),
        .imem_error (rom_error)
    );

    dmem_ram u_dmem_ram (
        .clk        (clk),
        .rst_n      (rst_n),
        .addr       (dmem_addr),
        .wdata      (dmem_wdata),
        .wstrb      (dmem_wstrb),
        .dmem_valid (ram_valid),
        .dmem_write (dmem_write),
        .rdata      (ram_rdata),
        .dmem_ready (ram_ready),
        .dmem_error (ram_error)
    );

    mmio u_mmio (
        .clk         (clk),
        .rst_n       (rst_n),
        .addr        (dmem_addr),
        .wdata       (dmem_wdata),
        .wstrb       (dmem_wstrb),
        .mmio_valid  (mmio_valid),
        .dmem_write  (dmem_write),
        .mmio_rdata  (mmio_rdata),
        .mmio_ready  (mmio_ready),
        .mmio_error  (mmio_error),
        .sw_sync     (sw_sync),
        .key_level   (key_level),
        .led_reg     (led_reg),
        .seg_reg     (seg_reg),
        .test_status (test_status)
    );

endmodule
