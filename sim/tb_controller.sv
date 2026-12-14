`timescale 1ns / 1ps
`include "cpu_defs.vh"

module tb_controller;
    reg clk = 0, rst_n = 0;
    reg imem_error = 0, dmem_error = 0;
    always #5 clk = ~clk;

    wire [31:0] pc, ir, aluout, dmem_addr, dmem_wdata;
    wire [3:0] dmem_wstrb;
    wire load_unsigned;
    wire [4:0] rs1, rs2, rd;
    wire [3:0] ir_kind, alu_kind, trap_reason_next;
    wire [2:0] imm_kind, branch_cond;
    wire [1:0] mem_size, alu_a_sel, wb_sel, pc_sel;
    wire alu_b_sel, pc_we, ir_we, ab_we, aluout_we, mdr_we, reg_we;
    wire imem_valid, dmem_valid, dmem_write, retire_valid, trap_set;
    wire cmp_eq, cmp_lt, cmp_ltu;

    reg [31:0] rom [0:63];
    // Both memory ports insert two wait cycles. The data model holds one word.
    reg [31:0] data_word;
    integer imem_wait, dmem_wait, reads, writes;
    wire imem_ready = (imem_wait == 2);
    wire dmem_ready = (dmem_wait == 2);

    decoder u_decoder(
        .ir(ir), .rs1(rs1), .rs2(rs2), .rd(rd),
        .ir_kind(ir_kind), .alu_kind(alu_kind), .imm_kind(imm_kind),
        .branch_cond(branch_cond), .mem_size(mem_size), .load_unsigned(load_unsigned)
    );

    controller u_controller(
        .clk(clk), .rst_n(rst_n), .ir_kind(ir_kind),
        .branch_cond(branch_cond), .mem_size(mem_size),
        .imem_ready(imem_ready), .imem_error(imem_error),
        .dmem_ready(dmem_ready), .dmem_error(dmem_error),
        .cmp_eq(cmp_eq), .cmp_lt(cmp_lt), .cmp_ltu(cmp_ltu),
        .pc_low(pc[1:0]), .aluout_low(aluout[1:0]),
        .imem_valid(imem_valid), .dmem_valid(dmem_valid), .dmem_write(dmem_write),
        .pc_we(pc_we), .ir_we(ir_we), .ab_we(ab_we),
        .aluout_we(aluout_we), .mdr_we(mdr_we), .reg_we(reg_we),
        .alu_a_sel(alu_a_sel), .alu_b_sel(alu_b_sel),
        .wb_sel(wb_sel), .pc_sel(pc_sel),
        .retire_valid(retire_valid), .trap_set(trap_set), .trap_reason_next(trap_reason_next)
    );

    datapath u_datapath(
        .clk(clk), .rst_n(rst_n),
        .pc_we(pc_we), .ir_we(ir_we), .ab_we(ab_we), .aluout_we(aluout_we),
        .mdr_we(mdr_we), .reg_we(reg_we),
        .alu_a_sel(alu_a_sel), .alu_b_sel(alu_b_sel), .alu_op(alu_kind),
        .wb_sel(wb_sel), .pc_sel(pc_sel), .imm_sel(imm_kind),
        .rs1(rs1), .rs2(rs2), .rd(rd),
        .imem_rdata(rom[pc[7:2]]), .dmem_rdata(data_word),
        .dmem_write(dmem_write), .mem_size(mem_size), .load_unsigned(load_unsigned),
        .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata), .dmem_wstrb(dmem_wstrb),
        .pc(pc), .ir(ir), .ir_pc(), .a_tmp(), .b_tmp(), .aluout(aluout), .mdr(),
        .cmp_eq(cmp_eq), .cmp_lt(cmp_lt), .cmp_ltu(cmp_ltu)
    );

    always @(posedge clk) begin
        if (!rst_n) begin
            imem_wait <= 0;
            dmem_wait <= 0;
            data_word <= 0;
            reads <= 0;
            writes <= 0;
        end else begin
            imem_wait <= (!imem_valid || imem_ready) ? 0 : imem_wait + 1;
            dmem_wait <= (!dmem_valid || dmem_ready) ? 0 : dmem_wait + 1;
            if (dmem_valid && dmem_ready && !dmem_error) begin
                if (dmem_write) begin
                    if (dmem_addr !== 32'd12 || dmem_wstrb !== 4'b1111)
                        $fatal(1, "Wrong SW address or byte mask");
                    data_word <= dmem_wdata;
                    writes <= writes + 1;
                end else begin
                    if (dmem_addr !== {aluout[31:2], 2'b00} || dmem_wstrb !== 4'b0000)
                        $fatal(1, "Wrong read address or byte mask");
                    if (mem_size == `CPU_MEM_WORD && dmem_addr !== 32'd12)
                        $fatal(1, "Wrong LW address");
                    reads <= reads + 1;
                end
            end

            if (ir_we !== (imem_valid && imem_ready && !imem_error))
                $fatal(1, "IR handshake mismatch");
            if (mdr_we !== (dmem_valid && dmem_ready && !dmem_error && !dmem_write))
                $fatal(1, "MDR handshake mismatch");
            if (pc_we !== retire_valid || (reg_we && !retire_valid))
                $fatal(1, "Commit write enable mismatch");
            if (trap_set && (pc_we || reg_we || ir_we || mdr_we))
                $fatal(1, "Writes on trapping instruction");
        end
    end

    function automatic [31:0] branch_word(
        input [12:0] offset, input [4:0] l, input [4:0] r, input [2:0] f
    );
        branch_word = {offset[12],offset[10:5],r,l,f,offset[4:1],offset[11],7'h63};
    endfunction

    task automatic reset_cpu;
        begin
            @(negedge clk);
            rst_n = 0;
            repeat (2) @(negedge clk);
            rst_n = 1;
        end
    endtask

    task automatic commit(
        input [31:0] old_pc, input [31:0] next_pc,
        input [4:0] expected_rd, input [31:0] expected_data
    );
        begin
            @(negedge clk);
            while (retire_valid !== 1'b1) begin
                if (trap_set) $fatal(1, "Unexpected trap at %h: %d", pc, trap_reason_next);
                @(negedge clk);
            end
            if (pc !== old_pc || reg_we !== (expected_rd != 0) ||
                (reg_we && rd !== expected_rd))
                $fatal(1, "Wrong commit at %h, expected %h", pc, old_pc);
            @(posedge clk);
            #1;
            if (pc !== next_pc)
                $fatal(1, "Wrong next PC %h, expected %h", pc, next_pc);
            if (expected_rd != 0 && u_datapath.u_regfile.regs[expected_rd] !== expected_data)
                $fatal(1, "Wrong x%0d at PC %h", expected_rd, old_pc);
        end
    endtask

    task automatic fault(input [31:0] at_pc, input [3:0] reason);
        begin
            @(negedge clk);
            while (trap_set !== 1'b1) begin
                if (retire_valid) $fatal(1, "Faulting instruction retired at %h", pc);
                @(negedge clk);
            end
            if (trap_reason_next !== reason || pc !== at_pc)
                $fatal(1, "Wrong trap at %h, reason %d, expected %d", pc, trap_reason_next, reason);
            if ((reason == `CPU_TRAP_LOAD_ALIGN || reason == `CPU_TRAP_STORE_ALIGN) && dmem_valid)
                $fatal(1, "Misaligned request was issued");
            @(posedge clk);
            #1;
            if (trap_set || imem_valid || dmem_valid || reg_we || pc_we)
                $fatal(1, "TRAP must hold without repeating events");
        end
    endtask

    task automatic check_branch(input [2:0] f, input take);
        begin
            rom[0] = 32'hfff00093; // x1 = -1
            rom[1] = 32'h00100113; // x2 = 1
            rom[2] = branch_word(13'd8, 5'd1, 5'd2, f);
            reset_cpu();
            commit(0, 4, 1, 32'hffff_ffff);
            commit(4, 8, 2, 1);
            commit(8, take ? 16 : 12, 0, 0);
        end
    endtask

    initial begin
        rom[0]  = 32'h00500093; // addi x1, x0, 5
        rom[1]  = 32'h00300113; // addi x2, x0, 3
        rom[2]  = 32'h402081b3; // sub x3, x1, x2
        rom[3]  = 32'h00219213; // slli x4, x3, 2
        rom[4]  = 32'h123452b7; // lui x5, 0x12345
        rom[5]  = 32'h00001317; // auipc x6, 1
        rom[6]  = 32'h00302623; // sw x3, 12(x0)
        rom[7]  = 32'h00c02383; // lw x7, 12(x0)
        rom[8]  = branch_word(13'd8, 5'd3, 5'd7, 3'b000);
        rom[9]  = 32'h00000000;
        rom[10] = branch_word(13'd2, 5'd3, 5'd7, 3'b001); // not taken, unaligned target
        rom[11] = 32'h0080046f; // jal x8, +8
        rom[12] = 32'h00000000;
        rom[13] = 32'h04100493; // x9 = 65
        rom[14] = 32'h00048567; // jalr x10, 0(x9), target 64
        rom[15] = 32'h00000000;
        rom[16] = 32'h0ff0000f; // fence
        rom[17] = 32'h00000073; // ecall
        reset_cpu();
        commit( 0,  4,  1, 5);
        commit( 4,  8,  2, 3);
        commit( 8, 12,  3, 2);
        commit(12, 16,  4, 8);
        commit(16, 20,  5, 32'h12345000);
        commit(20, 24,  6, 32'h00001014);
        commit(24, 28,  0, 0);
        commit(28, 32,  7, 2);
        commit(32, 40,  0, 0);
        commit(40, 44,  0, 0);
        commit(44, 52,  8, 48);
        commit(52, 56,  9, 65);
        commit(56, 64, 10, 60);
        commit(64, 68,  0, 0);
        fault(68, `CPU_TRAP_ECALL);
        if (reads != 1 || writes != 1) $fatal(1, "Repeated data-memory request");

        check_branch(3'b000, 0);
        check_branch(3'b001, 1);
        check_branch(3'b100, 1);
        check_branch(3'b101, 0);
        check_branch(3'b110, 0);
        check_branch(3'b111, 1);

        rom[0] = branch_word(13'd2, 5'd0, 5'd0, 3'b000);
        reset_cpu();
        fault(0, `CPU_TRAP_TARGET_ALIGN);

        rom[0] = 32'h00101083; // lh x1, 1(x0)
        reset_cpu();
        fault(0, `CPU_TRAP_LOAD_ALIGN);

        rom[0] = 32'h00102123; // sw x1, 2(x0)
        reset_cpu();
        fault(0, `CPU_TRAP_STORE_ALIGN);

        rom[0] = 32'h00300083; // lb x1, 3(x0), check request and commit
        reset_cpu();
        commit(0, 4, 1, 0);
        if (reads != 1 || aluout !== 32'd3) $fatal(1, "Byte request failed");

        rom[0] = 32'h00201083; // lh x1, 2(x0), check request and commit
        reset_cpu();
        commit(0, 4, 1, 0);
        if (reads != 1 || aluout !== 32'd2) $fatal(1, "Halfword request failed");

        rom[0] = 32'h00700093; // x1 = 7
        rom[1] = 32'h00008167; // jalr x2, 0(x1), target 6
        reset_cpu();
        commit(0, 4, 1, 7);
        fault(4, `CPU_TRAP_TARGET_ALIGN);
        if (u_datapath.u_regfile.regs[2] !== 32'd0) $fatal(1, "Bad JALR wrote link");

        rom[0] = 32'h00100073;
        reset_cpu();
        fault(0, `CPU_TRAP_EBREAK);

        rom[0] = 32'h00000000;
        reset_cpu();
        fault(0, `CPU_TRAP_ILLEGAL_INSTR);

        imem_error = 1;
        reset_cpu();
        fault(0, `CPU_TRAP_FETCH_ACCESS);
        imem_error = 0;

        dmem_error = 1;
        rom[0] = 32'h00002083; // lw x1, 0(x0)
        reset_cpu();
        fault(0, `CPU_TRAP_LOAD_ACCESS);

        rom[0] = 32'h00102023; // sw x1, 0(x0)
        reset_cpu();
        fault(0, `CPU_TRAP_STORE_ACCESS);
        if (writes != 0) $fatal(1, "Failed store wrote memory");

        $display("PASS tb_controller: commits, branch conditions, links, memory waits and traps");
        $finish;
    end

    initial begin
        #20000;
        $fatal(1, "Controller test timed out");
    end
endmodule
