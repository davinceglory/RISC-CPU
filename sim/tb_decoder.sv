`timescale 1ns / 1ps
`include "cpu_defs.vh"

module tb_decoder;
    reg [31:0] ir;
    wire [4:0] rd, rs1, rs2;
    wire [`CPU_INST_KIND_W-1:0] ir_kind;
    wire [`CPU_ALU_OP_W-1:0] alu_kind;
    wire [`CPU_IMM_SEL_W-1:0] imm_kind;
    wire [`CPU_BR_COND_W-1:0] branch_cond;
    wire [`CPU_MEM_SIZE_W-1:0] mem_size;
    wire load_unsigned;

    decoder dut(.*);

    task check(
        input string label,
        input [31:0] word,
        input [`CPU_INST_KIND_W-1:0] expected_kind,
        input [`CPU_ALU_OP_W-1:0] expected_alu,
        input [`CPU_IMM_SEL_W-1:0] expected_imm,
        input [`CPU_BR_COND_W-1:0] expected_branch,
        input [`CPU_MEM_SIZE_W-1:0] expected_size,
        input expected_unsigned
    );
        begin
            ir = word;
            #1;
            if ({ir_kind, alu_kind, imm_kind, branch_cond, mem_size, load_unsigned} !==
                {expected_kind, expected_alu, expected_imm, expected_branch, expected_size, expected_unsigned})
                $fatal(1, "Decode failed for %s (word %h)", label, word);
            if ({rd, rs1, rs2} !== {word[11:7], word[19:15], word[24:20]})
                $fatal(1, "Register fields failed for %s", label);
        end
    endtask

    initial begin
        check("ADD", 32'h009302b3, `CPU_INST_R, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SUB", 32'h409302b3, `CPU_INST_R, `CPU_ALU_SUB, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLL", 32'h009312b3, `CPU_INST_R, `CPU_ALU_SLL, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLT", 32'h009322b3, `CPU_INST_R, `CPU_ALU_SLT, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLTU", 32'h009332b3, `CPU_INST_R, `CPU_ALU_SLTU, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("XOR", 32'h009342b3, `CPU_INST_R, `CPU_ALU_XOR, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SRL", 32'h009352b3, `CPU_INST_R, `CPU_ALU_SRL, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SRA", 32'h409352b3, `CPU_INST_R, `CPU_ALU_SRA, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("OR", 32'h009362b3, `CPU_INST_R, `CPU_ALU_OR, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("AND", 32'h009372b3, `CPU_INST_R, `CPU_ALU_AND, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("ADDI", 32'hfe330293, `CPU_INST_OP_IMM, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLTI", 32'hfe332293, `CPU_INST_OP_IMM, `CPU_ALU_SLT, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLTIU", 32'hfe333293, `CPU_INST_OP_IMM, `CPU_ALU_SLTU, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("XORI", 32'hfe334293, `CPU_INST_OP_IMM, `CPU_ALU_XOR, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("ORI", 32'hfe336293, `CPU_INST_OP_IMM, `CPU_ALU_OR, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("ANDI", 32'hfe337293, `CPU_INST_OP_IMM, `CPU_ALU_AND, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SLLI", 32'h01f31293, `CPU_INST_OP_IMM, `CPU_ALU_SLL, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SRLI", 32'h01f35293, `CPU_INST_OP_IMM, `CPU_ALU_SRL, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SRAI", 32'h41f35293, `CPU_INST_OP_IMM, `CPU_ALU_SRA, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("LB", 32'hff830283, `CPU_INST_LOAD, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("LH", 32'hff831283, `CPU_INST_LOAD, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_HALF, 1'b0);
        check("LW", 32'hff832283, `CPU_INST_LOAD, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_WORD, 1'b0);
        check("LBU", 32'hff834283, `CPU_INST_LOAD, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b1);
        check("LHU", 32'hff835283, `CPU_INST_LOAD, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_HALF, 1'b1);
        check("SB", 32'hca9302a3, `CPU_INST_STORE, `CPU_ALU_ADD, `CPU_IMM_S, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("SH", 32'hca9312a3, `CPU_INST_STORE, `CPU_ALU_ADD, `CPU_IMM_S, `CPU_BR_EQ, `CPU_MEM_HALF, 1'b0);
        check("SW", 32'hca9322a3, `CPU_INST_STORE, `CPU_ALU_ADD, `CPU_IMM_S, `CPU_BR_EQ, `CPU_MEM_WORD, 1'b0);
        check("BEQ", 32'hca9302e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("BNE", 32'hca9312e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_NE, `CPU_MEM_BYTE, 1'b0);
        check("BLT", 32'hca9342e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_LT, `CPU_MEM_BYTE, 1'b0);
        check("BGE", 32'hca9352e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_GE, `CPU_MEM_BYTE, 1'b0);
        check("BLTU", 32'hca9362e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_LTU, `CPU_MEM_BYTE, 1'b0);
        check("BGEU", 32'hca9372e3, `CPU_INST_BRANCH, `CPU_ALU_ADD, `CPU_IMM_B, `CPU_BR_GEU, `CPU_MEM_BYTE, 1'b0);
        check("JAL", 32'habcde2ef, `CPU_INST_JAL, `CPU_ALU_ADD, `CPU_IMM_J, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("JALR", 32'hff8302e7, `CPU_INST_JALR, `CPU_ALU_ADD, `CPU_IMM_I, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("LUI", 32'h923452b7, `CPU_INST_LUI, `CPU_ALU_ADD, `CPU_IMM_U, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("AUIPC", 32'h92345297, `CPU_INST_AUIPC, `CPU_ALU_ADD, `CPU_IMM_U, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("FENCE", 32'h0ff0000f, `CPU_INST_FENCE, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("ECALL", 32'h00000073, `CPU_INST_ECALL, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("EBREAK", 32'h00100073, `CPU_INST_EBREAK, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("FENCE with reserved operands", 32'habc2808f, `CPU_INST_FENCE, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("M extension", 32'h029302b3, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid SLLI", 32'h02031293, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid SRLI", 32'h02035293, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid SRAI", 32'h42035293, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid load", 32'h00033283, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid store", 32'hca9332a3, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid branch", 32'hca9322e3, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("invalid JALR", 32'h000312e7, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("FENCE.I", 32'h0000100f, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("CSR", 32'h00111073, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("ECALL with rd", 32'h000000f3, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("EBREAK with rs1", 32'h00108073, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        check("unknown", 32'h00000000, `CPU_INST_INVALID, `CPU_ALU_ADD, `CPU_IMM_NONE, `CPU_BR_EQ, `CPU_MEM_BYTE, 1'b0);
        $display("PASS: 40 RV32I instructions, width and unsigned flags, reserved FENCE, and 13 rejected encodings");
        $finish;
    end
endmodule
