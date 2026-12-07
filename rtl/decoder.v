`timescale 1ns / 1ps
`include "cpu_defs.vh"

module decoder(
    input [31:0] ir,
    output reg [4:0] rd, rs1, rs2,
    output reg [`CPU_INST_KIND_W-1:0] ir_kind,
    output reg [`CPU_ALU_OP_W-1:0] alu_kind,
    output reg [`CPU_IMM_SEL_W-1:0] imm_kind,
    output reg [`CPU_BR_COND_W-1:0] branch_cond,
    output reg [`CPU_MEM_SIZE_W-1:0] mem_size,
    output reg load_unsigned
);

    localparam [6:0] OPCODE_OP     = 7'b0110011;
    localparam [6:0] OPCODE_OP_IMM = 7'b0010011;
    localparam [6:0] OPCODE_LOAD   = 7'b0000011;
    localparam [6:0] OPCODE_STORE  = 7'b0100011;
    localparam [6:0] OPCODE_BR     = 7'b1100011;
    localparam [6:0] OPCODE_JAL    = 7'b1101111;
    localparam [6:0] OPCODE_JALR   = 7'b1100111;
    localparam [6:0] OPCODE_LUI    = 7'b0110111;
    localparam [6:0] OPCODE_AUIPC  = 7'b0010111;
    localparam [6:0] OPCODE_FENCE  = 7'b0001111;
    localparam [6:0] OPCODE_SYSTEM = 7'b1110011;

    reg [6:0] func7;
    reg [2:0] func3;
    reg [6:0] opcode;

    always @(*) begin
        rd     = ir[11:7];
        rs2    = ir[24:20];
        rs1    = ir[19:15];
        func7  = ir[31:25];
        func3  = ir[14:12];
        opcode = ir[6:0];

        ir_kind       = `CPU_INST_INVALID;
        alu_kind      = `CPU_ALU_ADD;
        imm_kind      = `CPU_IMM_NONE;
        branch_cond   = `CPU_BR_EQ;
        mem_size      = `CPU_MEM_BYTE;
        load_unsigned = 1'b0;

        case (opcode)
            OPCODE_OP: begin // 10种寄存器运算指令
                ir_kind = `CPU_INST_R;
                case ({func7, func3})
                    10'b0000000_000: alu_kind = `CPU_ALU_ADD;  // ADD
                    10'b0100000_000: alu_kind = `CPU_ALU_SUB;  // SUB
                    10'b0000000_111: alu_kind = `CPU_ALU_AND;  // AND
                    10'b0000000_110: alu_kind = `CPU_ALU_OR;   // OR
                    10'b0000000_100: alu_kind = `CPU_ALU_XOR;  // XOR
                    10'b0000000_001: alu_kind = `CPU_ALU_SLL;  // SLL
                    10'b0000000_101: alu_kind = `CPU_ALU_SRL;  // SRL
                    10'b0100000_101: alu_kind = `CPU_ALU_SRA;  // SRA
                    10'b0000000_010: alu_kind = `CPU_ALU_SLT;  // SLT
                    10'b0000000_011: alu_kind = `CPU_ALU_SLTU; // SLTU
                    default: ir_kind = `CPU_INST_INVALID;
                endcase
            end

            OPCODE_OP_IMM: begin // 9种立即数运算指令
                ir_kind = `CPU_INST_OP_IMM;
                imm_kind = `CPU_IMM_I;
                case (func3)
                    3'b000: alu_kind = `CPU_ALU_ADD;  // ADDI
                    3'b010: alu_kind = `CPU_ALU_SLT;  // SLTI
                    3'b011: alu_kind = `CPU_ALU_SLTU; // SLTIU
                    3'b100: alu_kind = `CPU_ALU_XOR;  // XORI
                    3'b110: alu_kind = `CPU_ALU_OR;   // ORI
                    3'b111: alu_kind = `CPU_ALU_AND;  // ANDI
                    3'b001: begin 
                        case (func7)
                            7'b0000000: alu_kind = `CPU_ALU_SLL; // SLLI
                            default: begin ir_kind = `CPU_INST_INVALID; imm_kind = `CPU_IMM_NONE; end
                        endcase
                    end
                    3'b101: begin 
                        case (func7)
                            7'b0000000: alu_kind = `CPU_ALU_SRL; // SRLI 
                            7'b0100000: alu_kind = `CPU_ALU_SRA; // SRAI
                            default: begin ir_kind = `CPU_INST_INVALID; imm_kind = `CPU_IMM_NONE; end
                        endcase
                    end
                    default: begin ir_kind = `CPU_INST_INVALID; imm_kind = `CPU_IMM_NONE; end
                endcase
            end

            OPCODE_LOAD: begin // 5种加载指令
                ir_kind = `CPU_INST_LOAD;
                case (func3)
                    3'b000: mem_size = `CPU_MEM_BYTE; // LB
                    3'b001: mem_size = `CPU_MEM_HALF; // LH
                    3'b010: mem_size = `CPU_MEM_WORD; // LW
                    3'b100: begin // LBU
                        mem_size      = `CPU_MEM_BYTE;
                        load_unsigned = 1'b1;
                    end
                    3'b101: begin // LHU
                        mem_size      = `CPU_MEM_HALF;
                        load_unsigned = 1'b1;
                    end
                    default: ir_kind = `CPU_INST_INVALID;
                endcase
                if (ir_kind == `CPU_INST_LOAD)
                    imm_kind = `CPU_IMM_I;
            end

            OPCODE_STORE: begin // 3种存储指令
                ir_kind = `CPU_INST_STORE;
                case (func3)
                    3'b000: mem_size = `CPU_MEM_BYTE; // SB
                    3'b001: mem_size = `CPU_MEM_HALF; // SH
                    3'b010: mem_size = `CPU_MEM_WORD; // SW
                    default: ir_kind = `CPU_INST_INVALID;
                endcase
                if (ir_kind == `CPU_INST_STORE)
                    imm_kind = `CPU_IMM_S;
            end

            OPCODE_BR: begin // 6种条件分支
                ir_kind = `CPU_INST_BRANCH;
                case (func3)
                    3'b000: branch_cond = `CPU_BR_EQ;  // BEQ
                    3'b001: branch_cond = `CPU_BR_NE;  // BNE
                    3'b100: branch_cond = `CPU_BR_LT;  // BLT
                    3'b101: branch_cond = `CPU_BR_GE;  // BGE
                    3'b110: branch_cond = `CPU_BR_LTU; // BLTU
                    3'b111: branch_cond = `CPU_BR_GEU; // BGEU
                    default: ir_kind = `CPU_INST_INVALID;
                endcase
                if (ir_kind == `CPU_INST_BRANCH)
                    imm_kind = `CPU_IMM_B;
            end

            OPCODE_JAL: begin // 1种无条件跳转指令JAL
                ir_kind  = `CPU_INST_JAL;
                imm_kind = `CPU_IMM_J;
            end

            OPCODE_JALR: begin // 1种无条件跳转指令JALR
                if (func3 == 3'b000) begin
                    ir_kind  = `CPU_INST_JALR;
                    imm_kind = `CPU_IMM_I;
                end
            end

            OPCODE_LUI: begin // 1种高位立即数运算指令LUI
                ir_kind  = `CPU_INST_LUI;
                imm_kind = `CPU_IMM_U;
            end

            OPCODE_AUIPC: begin // 1种高位立即数运算指令AUIPC
                ir_kind  = `CPU_INST_AUIPC;
                imm_kind = `CPU_IMM_U;
            end

            OPCODE_FENCE: begin // 1种访存顺序指令FENCE
                if (func3 == 3'b000)
                    ir_kind = `CPU_INST_FENCE;
            end

            OPCODE_SYSTEM: begin // 2种环境调用断点指令
                case (ir)
                    32'h0000_0073: ir_kind = `CPU_INST_ECALL; // ECALL
                    32'h0010_0073: ir_kind = `CPU_INST_EBREAK; // EBREAK
                    default: begin end
                endcase
            end

            default: begin end
        endcase
    end
endmodule