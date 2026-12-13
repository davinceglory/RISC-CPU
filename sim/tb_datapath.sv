`timescale 1ns / 1ps
`include "cpu_defs.vh"

// Exercise the decoder, controller and datapath with two wait cycles on each memory port.
module tb_datapath;
    reg clk = 0;
    reg rst_n = 0;
    always #5 clk = !clk;

    wire [31:0] pc, ir, ir_pc, aluout, dmem_addr;
    wire [3:0] dmem_wstrb;
    wire cmp_eq, cmp_lt, cmp_ltu, load_unsigned;
    wire [4:0] rs1, rs2, rd;
    wire [`CPU_INST_KIND_W-1:0] ir_kind;
    wire [`CPU_ALU_OP_W-1:0] alu_kind;
    wire [`CPU_IMM_SEL_W-1:0] imm_kind;
    wire [`CPU_BR_COND_W-1:0] branch_cond;
    wire [`CPU_MEM_SIZE_W-1:0] mem_size;
    wire [`CPU_TRAP_REASON_W-1:0] trap_reason_next;
    wire [1:0] alu_a_sel, wb_sel, pc_sel;
    wire alu_b_sel, pc_we, ir_we, ab_we, aluout_we, mdr_we, reg_we;
    wire imem_valid, dmem_valid, dmem_write, retire_valid, trap_set;
    integer imem_wait = 0, dmem_wait = 0;
    integer retire_count = 0, read_count = 0;
    reg [31:0] imem_rdata;
    wire imem_ready = (imem_wait == 2);
    wire dmem_ready = (dmem_wait == 2);

    decoder u_decoder (
        .ir(ir), .rs1(rs1), .rs2(rs2), .rd(rd),
        .ir_kind(ir_kind), .alu_kind(alu_kind), .imm_kind(imm_kind),
        .branch_cond(branch_cond), .mem_size(mem_size), .load_unsigned(load_unsigned)
    );

    controller u_controller (
        .clk(clk), .rst_n(rst_n), .ir_kind(ir_kind),
        .branch_cond(branch_cond), .mem_size(mem_size),
        .imem_ready(imem_ready), .imem_error(1'b0),
        .dmem_ready(dmem_ready), .dmem_error(1'b0),
        .cmp_eq(cmp_eq), .cmp_lt(cmp_lt), .cmp_ltu(cmp_ltu),
        .pc_low(pc[1:0]), .aluout_low(aluout[1:0]),
        .imem_valid(imem_valid), .dmem_valid(dmem_valid), .dmem_write(dmem_write),
        .pc_we(pc_we), .ir_we(ir_we), .ab_we(ab_we), .aluout_we(aluout_we),
        .mdr_we(mdr_we), .reg_we(reg_we),
        .alu_a_sel(alu_a_sel), .alu_b_sel(alu_b_sel),
        .wb_sel(wb_sel), .pc_sel(pc_sel),
        .retire_valid(retire_valid), .trap_set(trap_set),
        .trap_reason_next(trap_reason_next)
    );

    datapath u_datapath (
        .clk(clk), .rst_n(rst_n),
        .pc_we(pc_we), .ir_we(ir_we), .ab_we(ab_we),
        .aluout_we(aluout_we), .mdr_we(mdr_we), .reg_we(reg_we),
        .alu_a_sel(alu_a_sel), .alu_b_sel(alu_b_sel),
        .wb_sel(wb_sel), .pc_sel(pc_sel), .alu_op(alu_kind), .imm_sel(imm_kind),
        .rs1(rs1), .rs2(rs2), .rd(rd),
        .imem_rdata(imem_rdata), .dmem_rdata(dmem_ready ? 32'd42 : 32'd0),
        .dmem_write(dmem_write), .mem_size(mem_size), .load_unsigned(load_unsigned),
        .pc(pc), .ir(ir), .ir_pc(ir_pc), .aluout(aluout),
        .a_tmp(), .b_tmp(), .mdr(), .dmem_wdata(),
        .dmem_addr(dmem_addr), .dmem_wstrb(dmem_wstrb),
        .cmp_eq(cmp_eq), .cmp_lt(cmp_lt), .cmp_ltu(cmp_ltu)
    );

    always @* begin
        case (pc)
            32'd0:  imem_rdata = 32'h00d00313; // addi x6, x0, 13
            32'd4:  imem_rdata = 32'h00400393; // addi x7, x0, 4
            32'd8:  imem_rdata = 32'h007302b3; // add x5, x6, x7
            32'd12: imem_rdata = 32'h40728433; // sub x8, x5, x7
            32'd16: imem_rdata = 32'hffc40493; // addi x9, x8, -4
            32'd20: imem_rdata = 32'h0083a503; // lw x10, 8(x7)
            32'd24: imem_rdata = 32'h0023a583; // lw x11, 2(x7), misaligned
            default: imem_rdata = 32'b0;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n || !imem_valid || imem_ready)
            imem_wait <= 0;
        else
            imem_wait <= imem_wait + 1;

        if (!rst_n || !dmem_valid || dmem_ready)
            dmem_wait <= 0;
        else
            dmem_wait <= dmem_wait + 1;

        if (rst_n) begin
            if (imem_wait != 0 && imem_valid !== 1'b1)
                $fatal(1, "Fetch request dropped before handshake");
            if (dmem_wait != 0 && dmem_valid !== 1'b1)
                $fatal(1, "Read request dropped before handshake");
            if (ir_we !== (imem_valid && imem_ready))
                $fatal(1, "IR write did not match fetch handshake");
            if (mdr_we !== (dmem_valid && dmem_ready))
                $fatal(1, "MDR write did not match read handshake");
            if (pc !== (retire_count * 4) || pc_we !== retire_valid || reg_we !== retire_valid)
                $fatal(1, "PC or register write did not match normal commit");
            if (retire_valid && ir_pc !== pc)
                $fatal(1, "Wrong instruction PC at commit");
            if (dmem_valid && (aluout !== 32'd12 || dmem_addr !== 32'd12 ||
                               dmem_write !== 1'b0 || dmem_wstrb !== 4'b0))
                $fatal(1, "Unexpected data-memory request");
            if (dmem_valid && dmem_ready)
                read_count <= read_count + 1;
            if (retire_valid)
                retire_count <= retire_count + 1;

            if (trap_set) begin
                if (trap_reason_next !== `CPU_TRAP_LOAD_ALIGN || pc !== 32'd24 || aluout !== 32'd6 ||
                    retire_count != 6 || read_count != 1 || dmem_valid || pc_we || reg_we)
                    $fatal(1, "Unexpected trap or commit state");
                if (u_datapath.u_regfile.regs[5] !== 32'd17 ||
                    u_datapath.u_regfile.regs[8] !== 32'd13 ||
                    u_datapath.u_regfile.regs[9] !== 32'd9 ||
                    u_datapath.u_regfile.regs[10] !== 32'd42 ||
                    u_datapath.u_regfile.regs[11] !== 32'd0)
                    $fatal(1, "Incorrect register writeback");
                $display("PASS tb_datapath: ADD, SUB, signed ADDI, LW, wait states, and LW alignment");
                $finish;
            end
        end
    end

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;
        #2000;
        $fatal(1, "Timed out");
    end
endmodule
