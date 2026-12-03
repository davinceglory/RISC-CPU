`ifndef CPU_DEFS_VH
`define CPU_DEFS_VH


// decoder -> controller: 指令类别
`define CPU_INST_KIND_W   4
`define CPU_INST_INVALID  4'd0
`define CPU_INST_R        4'd1
`define CPU_INST_LOAD     4'd2
`define CPU_INST_STORE    4'd3
`define CPU_INST_BRANCH   4'd4
`define CPU_INST_OP_IMM   4'd5
`define CPU_INST_JAL      4'd6
`define CPU_INST_JALR     4'd7
`define CPU_INST_LUI      4'd8
`define CPU_INST_AUIPC    4'd9
`define CPU_INST_FENCE    4'd10
`define CPU_INST_ECALL    4'd11
`define CPU_INST_EBREAK   4'd12

// decoder -> controller -> alu: ALU运算
`define CPU_ALU_OP_W      4
`define CPU_ALU_ADD       4'b0000
`define CPU_ALU_SUB       4'b0001
`define CPU_ALU_AND       4'b0010
`define CPU_ALU_OR        4'b0011
`define CPU_ALU_XOR       4'b0100
`define CPU_ALU_SLL       4'b0101
`define CPU_ALU_SRL       4'b0110
`define CPU_ALU_SRA       4'b0111
`define CPU_ALU_SLT       4'b1000
`define CPU_ALU_SLTU      4'b1001

// decoder -> immgen: 立即数格式
`define CPU_IMM_SEL_W     3
`define CPU_IMM_NONE      3'd0
`define CPU_IMM_I         3'd1
`define CPU_IMM_S         3'd2
`define CPU_IMM_B         3'd3
`define CPU_IMM_J         3'd4
`define CPU_IMM_U         3'd5

// decoder -> controller: 分支条件
`define CPU_BR_COND_W     3
`define CPU_BR_EQ         3'b000
`define CPU_BR_NE         3'b001
`define CPU_BR_LT         3'b100
`define CPU_BR_GE         3'b101
`define CPU_BR_LTU        3'b110
`define CPU_BR_GEU        3'b111

// decoder -> load/store datapath: 访存宽度
`define CPU_MEM_SIZE_W    2
`define CPU_MEM_BYTE      2'b00
`define CPU_MEM_HALF      2'b01
`define CPU_MEM_WORD      2'b10

// controller -> datapath: 四组MUX的选择码
`define CPU_ALU_A_SEL_W   2     //ALU_A处的MUX
`define CPU_ALU_A_TMP     2'b00
`define CPU_ALU_A_IR_PC   2'b01
`define CPU_ALU_A_ZERO    2'b10
`define CPU_ALU_B_SEL_W   1     //ALU_B处的MUX
`define CPU_ALU_B_TMP     1'b0
`define CPU_ALU_B_IMM     1'b1
`define CPU_WB_SEL_W      2     //WB处的MUX
`define CPU_WB_ALU        2'b00
`define CPU_WB_LOAD_RESULT 2'b01
`define CPU_WB_PC4        2'b10
`define CPU_PC_SEL_W      2     //PC处的MUX
`define CPU_PC_SEQ        2'b00
`define CPU_PC_TARGET     2'b01
`define CPU_PC_JALR       2'b10

// 复位地址和异常原因
`define CPU_RESET_PC 32'h00000000       //复位地址
`define CPU_TRAP_REASON_W       4       //异常原因
`define CPU_TRAP_NONE           4'd0
`define CPU_TRAP_ILLEGAL_INSTR  4'd1
`define CPU_TRAP_FETCH_ALIGN    4'd2
`define CPU_TRAP_FETCH_ACCESS   4'd3
`define CPU_TRAP_TARGET_ALIGN   4'd4
`define CPU_TRAP_LOAD_ALIGN     4'd5
`define CPU_TRAP_LOAD_ACCESS    4'd6
`define CPU_TRAP_STORE_ALIGN    4'd7
`define CPU_TRAP_STORE_ACCESS   4'd8
`define CPU_TRAP_ECALL          4'd9
`define CPU_TRAP_EBREAK         4'd10

`endif
