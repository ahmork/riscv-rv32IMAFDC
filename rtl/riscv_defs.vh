// Shared RISC-V encodings and datapath select codes.
`ifndef RISCV_DEFS_VH
`define RISCV_DEFS_VH

// Major opcodes, instr[6:0]
`define OP_LOAD      7'b0000011
`define OP_LOAD_FP   7'b0000111
`define OP_OP_IMM    7'b0010011
`define OP_AUIPC     7'b0010111
`define OP_STORE     7'b0100011
`define OP_STORE_FP  7'b0100111
`define OP_AMO       7'b0101111
`define OP_OP        7'b0110011
`define OP_LUI       7'b0110111
`define OP_MADD      7'b1000011
`define OP_MSUB      7'b1000111
`define OP_NMSUB     7'b1001011
`define OP_NMADD     7'b1001111
`define OP_OP_FP     7'b1010011
`define OP_BRANCH    7'b1100011
`define OP_JALR      7'b1100111
`define OP_JAL       7'b1101111
`define OP_SYSTEM    7'b1110011

// ImmSrcD: immediate format selected for the Extend unit
`define IMM_I 3'b000
`define IMM_S 3'b001
`define IMM_B 3'b010
`define IMM_J 3'b011
`define IMM_U 3'b100
`define IMM_ZERO 3'b111

// ResultSrcD/E/M/W: source of the value written back to the register file
`define RESULT_ALU 2'b00
`define RESULT_MEM 2'b01
`define RESULT_PC4 2'b10

// ALUOpD: coarse operation class decoded by the main decoder
`define ALUOP_ADD    2'b00
`define ALUOP_BRANCH 2'b01
`define ALUOP_FUNCT  2'b10

// ALUControlD/E
`define ALU_ADD  4'b0000
`define ALU_SUB  4'b0001
`define ALU_AND  4'b0010
`define ALU_OR   4'b0011
`define ALU_XOR  4'b0100
`define ALU_SLT  4'b0101
`define ALU_SLTU 4'b0110
`define ALU_SLL  4'b0111
`define ALU_SRL  4'b1000
`define ALU_SRA  4'b1001

// ALUSrcAD/E: ALU operand A
`define SRCA_RS1  2'b00
`define SRCA_PC   2'b01
`define SRCA_ZERO 2'b10

// Forwarding mux selects (ForwardAE/BE and the FForward* equivalents)
`define FWD_NONE 2'b00
`define FWD_W    2'b01
`define FWD_M    2'b10

`endif
