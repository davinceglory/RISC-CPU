`timescale 1ns / 1ps
`include "cpu_defs.vh"

module controller(
    input clk,
    input rst_n,
    input [`CPU_INST_KIND_W-1:0] ir_kind,
    input [`CPU_ALU_OP_W-1:0] alu_kind,
    input [`CPU_BR_COND_W-1:0] branch_cond,
    input [`CPU_MEM_SIZE_W-1:0] mem_size,

    input imem_ready,
    input imem_error,
    input dmem_ready,
    input dmem_error,

    input cmp_eq, cmp_lt, cmp_ltu,
    input [1:0] pc_low,      // 接 datapath.pc[1:0]
    input [1:0] aluout_low,  // 接 datapath.aluout[1:0]

    output reg pc_we,
    output reg ir_we,
    output reg ab_we,
    output reg aluout_we,
    output reg reg_we,
    output reg imem_valid,
    output reg dmem_valid,
    output reg dmem_write,
    output reg mdr_we,
    output reg [`CPU_ALU_A_SEL_W-1:0] alu_a_sel,
    output reg alu_b_sel,
    output reg [`CPU_ALU_OP_W-1:0] alu_op,
    output reg [`CPU_WB_SEL_W-1:0] wb_sel,
    output reg [`CPU_PC_SEL_W-1:0] pc_sel,

    output reg retire_valid,
    output reg trap_set,
    output reg [`CPU_TRAP_REASON_W-1:0] trap_reason_next
);

    localparam [2:0] IF   = 3'd0;
    localparam [2:0] ID   = 3'd1;
    localparam [2:0] EXEC = 3'd2;
    localparam [2:0] MEM  = 3'd3;
    localparam [2:0] WB   = 3'd4;
    localparam [2:0] TRAP = 3'd5;

    reg [2:0] state, nstate;
    reg branch_taken;
    reg addr_misaligned;
    wire jump_misaligned;

    // JALR 的 PC 选择器会清 bit 0，所以对齐检查只看 bit 1。
    assign jump_misaligned = (ir_kind == `CPU_INST_JALR) ? aluout_low[1] : (|aluout_low);


    always @(*) begin
        case (branch_cond)
            `CPU_BR_EQ:  branch_taken =  cmp_eq;
            `CPU_BR_NE:  branch_taken = !cmp_eq;
            `CPU_BR_LT:  branch_taken =  cmp_lt;
            `CPU_BR_GE:  branch_taken = !cmp_lt;
            `CPU_BR_LTU: branch_taken =  cmp_ltu;
            `CPU_BR_GEU: branch_taken = !cmp_ltu;
            default:     branch_taken = 1'b0;
        endcase

        case (mem_size)
            `CPU_MEM_BYTE: addr_misaligned = 1'b0;
            `CPU_MEM_HALF: addr_misaligned = aluout_low[0];
            `CPU_MEM_WORD: addr_misaligned = |aluout_low;
            default:       addr_misaligned = 1'b1;
        endcase
    end


    always @(posedge clk) begin
        if (!rst_n)
            state <= IF;
        else
            state <= nstate;
    end

    always @(*) begin
        nstate = state;

        imem_valid = 1'b0;
        dmem_valid = 1'b0;
        dmem_write = 1'b0;
        pc_we      = 1'b0;
        ir_we      = 1'b0;
        ab_we      = 1'b0;
        aluout_we  = 1'b0;
        mdr_we     = 1'b0;
        reg_we     = 1'b0;

        alu_a_sel = `CPU_ALU_A_TMP;
        alu_b_sel = `CPU_ALU_B_TMP;
        alu_op    = `CPU_ALU_ADD;
        wb_sel    = `CPU_WB_ALU;
        pc_sel    = `CPU_PC_SEQ;

        retire_valid     = 1'b0;
        trap_set         = 1'b0;
        trap_reason_next = `CPU_TRAP_NONE;

        if (rst_n) begin
            case (state)
                IF: begin
                    if (|pc_low)
                        trap_reason_next = `CPU_TRAP_FETCH_ALIGN;
                    else begin
                        imem_valid = 1'b1;
                        if (imem_ready) begin
                            if (imem_error)
                                trap_reason_next = `CPU_TRAP_FETCH_ACCESS;
                            else begin
                                ir_we  = 1'b1; // 同拍锁存 IR 和 IR_PC
                                nstate = ID;
                            end
                        end
                    end
                end

                ID: begin
                    case (ir_kind)
                        `CPU_INST_R, `CPU_INST_OP_IMM,
                        `CPU_INST_LOAD, `CPU_INST_STORE,
                        `CPU_INST_BRANCH, `CPU_INST_JAL, `CPU_INST_JALR,
                        `CPU_INST_LUI, `CPU_INST_AUIPC: begin
                            ab_we  = 1'b1;
                            nstate = EXEC;
                        end
                        // 单条阻塞执行，之前的访存完成后才会取到 FENCE。
                        `CPU_INST_FENCE:  nstate = WB;
                        `CPU_INST_ECALL:  trap_reason_next = `CPU_TRAP_ECALL;
                        `CPU_INST_EBREAK: trap_reason_next = `CPU_TRAP_EBREAK;
                        default:          trap_reason_next = `CPU_TRAP_ILLEGAL_INSTR;
                    endcase
                end

                EXEC: begin
                    case (ir_kind)
                        `CPU_INST_R: begin
                            alu_op = alu_kind; // A_tmp op B_tmp
                            nstate = WB;
                        end

                        `CPU_INST_OP_IMM: begin
                            alu_b_sel = `CPU_ALU_B_IMM;
                            alu_op    = alu_kind; // A_tmp op imm
                            nstate    = WB;
                        end

                        `CPU_INST_LOAD, `CPU_INST_STORE: begin
                            alu_b_sel = `CPU_ALU_B_IMM; // A_tmp + imm
                            nstate    = MEM;
                        end

                        `CPU_INST_BRANCH, `CPU_INST_JAL, `CPU_INST_AUIPC: begin
                            alu_a_sel = `CPU_ALU_A_IR_PC;
                            alu_b_sel = `CPU_ALU_B_IMM; // IR_PC + imm
                            nstate    = WB;
                        end

                        `CPU_INST_JALR: begin
                            alu_b_sel = `CPU_ALU_B_IMM; // 保存未清位的 A_tmp + imm
                            nstate    = WB;
                        end

                        `CPU_INST_LUI: begin
                            alu_a_sel = `CPU_ALU_A_ZERO;
                            alu_b_sel = `CPU_ALU_B_IMM; // 0 + U 型立即数
                            nstate    = WB;
                        end

                        default: trap_reason_next = `CPU_TRAP_ILLEGAL_INSTR;
                    endcase
                    if (trap_reason_next == `CPU_TRAP_NONE)
                        aluout_we = 1'b1;
                end

                MEM: begin
                    // 用 EXEC 已锁存的 ALUOut 检查对齐，再发数据请求。
                    if (addr_misaligned)
                        trap_reason_next = (ir_kind == `CPU_INST_STORE) ? `CPU_TRAP_STORE_ALIGN : `CPU_TRAP_LOAD_ALIGN;
                    else begin
                        dmem_valid = 1'b1;
                        dmem_write = (ir_kind == `CPU_INST_STORE);
                        if (dmem_ready) begin
                            if (dmem_error)
                                trap_reason_next = dmem_write ? `CPU_TRAP_STORE_ACCESS : `CPU_TRAP_LOAD_ACCESS;
                            else begin
                                mdr_we = (ir_kind == `CPU_INST_LOAD);
                                nstate = WB;
                            end
                        end
                    end
                end

                WB: begin
                    case (ir_kind)
                        `CPU_INST_R, `CPU_INST_OP_IMM, `CPU_INST_LUI, `CPU_INST_AUIPC: reg_we = 1'b1;
                        `CPU_INST_LOAD: begin
                            wb_sel = `CPU_WB_LOAD_RESULT;
                            reg_we = 1'b1;
                        end
                        `CPU_INST_STORE, `CPU_INST_FENCE: begin end
                        `CPU_INST_BRANCH: begin
                            if (branch_taken) begin
                                if (|aluout_low)
                                    trap_reason_next = `CPU_TRAP_TARGET_ALIGN;
                                else
                                    pc_sel = `CPU_PC_TARGET;
                            end
                        end
                        `CPU_INST_JAL, `CPU_INST_JALR: begin
                            if (jump_misaligned)
                                trap_reason_next = `CPU_TRAP_TARGET_ALIGN;
                            else begin
                                pc_sel = (ir_kind == `CPU_INST_JALR)
                                       ? `CPU_PC_JALR : `CPU_PC_TARGET;
                                wb_sel = `CPU_WB_PC4;
                                reg_we = 1'b1;
                            end
                        end
                        default: trap_reason_next = `CPU_TRAP_ILLEGAL_INSTR;
                    endcase

                    if (trap_reason_next == `CPU_TRAP_NONE) begin
                        pc_we        = 1'b1;
                        retire_valid = 1'b1;
                        nstate       = IF;
                    end
                end

                TRAP: nstate = TRAP;
                default: nstate = TRAP;
            endcase

            if (trap_reason_next != `CPU_TRAP_NONE) begin
                trap_set = 1'b1;
                nstate   = TRAP;
            end
        end
    end

endmodule
