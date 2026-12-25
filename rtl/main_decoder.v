// Main decoder: opcode (+ funct7/funct3 where needed) -> control signals for the Decode stage.
//
// Floating-point control outputs:
//   FRegWriteD  result is written to the FP register file
//   FPValidD    OP-FP or FMA instruction (goes through the FPU)
//   IsFMAD      one of FMADD/FMSUB/FNMSUB/FNMADD (three FP sources)
//   FMemWriteD  FSW/FSD (store data comes from the FP register file)
//   FPIntD      FP instruction whose result goes to the integer register file
//               (FEQ/FLT/FLE, FCVT.W[U].x, FCLASS, FMV.X.W)
//   CSRD        CSR access (only fflags/frm/fcsr are implemented)
//   FFmtD       0 = single, 1 = double (also FLW/FLD/FSW/FSD width)
//   FUse1D/2D/3D  instruction reads f[rs1] / f[rs2] / f[rs3]
`include "riscv_defs.vh"
module main_decoder (
    input  wire [6:0] op,
    input  wire [6:0] funct7,
    input  wire [2:0] funct3,

    output reg        RegWriteD,
    output reg [1:0]  ResultSrcD,
    output reg        MemWriteD,
    output reg        JumpD,
    output reg        BranchD,
    output reg [2:0]  ImmSrcD,
    output reg        ALUSrcD,
    output reg [1:0]  ALUOpD,
    output reg [1:0]  ALUSrcAD,     // ALU operand A: rs1 / PC (AUIPC) / zero (LUI)
    output reg        JalrD,        // jump target comes from the ALU: (rs1 + imm) & ~1
    output reg        MulDivD,
    output reg        AtomicD,

    output reg        FRegWriteD,
    output reg        FPValidD,
    output reg        IsFMAD,
    output reg        FMemWriteD,
    output reg        FPIntD,
    output reg        CSRD,
    output reg        FFmtD,
    output reg        FUse1D,
    output reg        FUse2D,
    output reg        FUse3D
);

always @(*) begin
    RegWriteD  = 1'b0;
    ResultSrcD = `RESULT_ALU;
    MemWriteD  = 1'b0;
    JumpD      = 1'b0;
    BranchD    = 1'b0;
    ImmSrcD    = `IMM_ZERO;
    ALUSrcD    = 1'b0;
    ALUOpD     = `ALUOP_ADD;
    ALUSrcAD   = `SRCA_RS1;
    JalrD      = 1'b0;
    MulDivD    = 1'b0;
    AtomicD    = 1'b0;
    FRegWriteD = 1'b0;
    FPValidD   = 1'b0;
    IsFMAD     = 1'b0;
    FMemWriteD = 1'b0;
    FPIntD     = 1'b0;
    CSRD       = 1'b0;
    FFmtD      = 1'b0;
    FUse1D     = 1'b0;
    FUse2D     = 1'b0;
    FUse3D     = 1'b0;

    case (op)
        `OP_OP: begin
            RegWriteD = 1'b1;
            ALUOpD    = `ALUOP_FUNCT;
            MulDivD   = (funct7 == 7'b0000001);
        end

        `OP_OP_IMM: begin
            RegWriteD = 1'b1;
            ALUSrcD   = 1'b1;
            ImmSrcD   = `IMM_I;
            ALUOpD    = `ALUOP_FUNCT;
        end

        `OP_LOAD: begin
            RegWriteD  = 1'b1;
            ALUSrcD    = 1'b1;
            ImmSrcD    = `IMM_I;
            ResultSrcD = `RESULT_MEM;
        end

        `OP_STORE: begin
            ALUSrcD   = 1'b1;
            ImmSrcD   = `IMM_S;
            MemWriteD = 1'b1;
        end

        `OP_BRANCH: begin
            BranchD = 1'b1;
            ImmSrcD = `IMM_B;
            ALUOpD  = `ALUOP_BRANCH;
        end

        `OP_JAL: begin
            RegWriteD  = 1'b1;
            JumpD      = 1'b1;
            ImmSrcD    = `IMM_J;
            ResultSrcD = `RESULT_PC4;
        end

        `OP_JALR: begin
            RegWriteD  = 1'b1;
            JumpD      = 1'b1;
            JalrD      = 1'b1;
            ALUSrcD    = 1'b1;
            ImmSrcD    = `IMM_I;
            ResultSrcD = `RESULT_PC4;
        end

        `OP_LUI: begin
            RegWriteD = 1'b1;
            ALUSrcD   = 1'b1;
            ImmSrcD   = `IMM_U;
            ALUSrcAD  = `SRCA_ZERO;
        end

        `OP_AUIPC: begin
            RegWriteD = 1'b1;
            ALUSrcD   = 1'b1;
            ImmSrcD   = `IMM_U;
            ALUSrcAD  = `SRCA_PC;
        end

        // LR/SC/AMO: the address is rs1 only, so the immediate operand is zero
        `OP_AMO: begin
            RegWriteD = 1'b1;
            ALUSrcD   = 1'b1;
            ImmSrcD   = `IMM_ZERO;
            AtomicD   = 1'b1;
        end

        // FLW/FLD: address = x[rs1] + imm, data goes to the FP register file
        `OP_LOAD_FP: begin
            FRegWriteD = 1'b1;
            ALUSrcD    = 1'b1;
            ImmSrcD    = `IMM_I;
            ResultSrcD = `RESULT_MEM;   // also engages the load-use stall logic
            FFmtD      = funct3[0];
        end

        // FSW/FSD: address = x[rs1] + imm, data comes from f[rs2]
        `OP_STORE_FP: begin
            ALUSrcD    = 1'b1;
            ImmSrcD    = `IMM_S;
            FMemWriteD = 1'b1;
            FUse2D     = 1'b1;
            FFmtD      = funct3[0];
        end

        `OP_MADD, `OP_MSUB, `OP_NMSUB, `OP_NMADD: begin
            FRegWriteD = 1'b1;
            FPValidD   = 1'b1;
            IsFMAD     = 1'b1;
            FUse1D     = 1'b1;
            FUse2D     = 1'b1;
            FUse3D     = 1'b1;
            FFmtD      = funct7[0];
        end

        `OP_OP_FP: begin
            FPValidD = 1'b1;
            FFmtD    = funct7[0];
            // FEQ/FLT/FLE, FCVT.W[U].x, FCLASS/FMV.X.W write the integer register file
            if (funct7[6:1] == 6'b101000 || funct7[6:1] == 6'b110000 || funct7[6:1] == 6'b111000) begin
                RegWriteD = 1'b1;
                FPIntD    = 1'b1;
            end else
                FRegWriteD = 1'b1;
            // FCVT.S.W / FMV.W.X read an integer register, not f[rs1]
            if (!(funct7[6:1] == 6'b110100 || funct7 == 7'b1111000))
                FUse1D = 1'b1;
            case (funct7[6:1])
                6'b000000, 6'b000010, 6'b000100, 6'b000110,     // FADD FSUB FMUL FDIV
                6'b001000, 6'b001010, 6'b101000: FUse2D = 1'b1; // FSGNJ* FMIN/MAX FEQ/FLT/FLE
                default: ;
            endcase
        end

        // CSRRW/CSRRS/CSRRC[I]; ECALL/EBREAK (funct3 = 0) are treated as no-ops
        `OP_SYSTEM: begin
            if (funct3 != 3'b000) begin
                RegWriteD = 1'b1;
                CSRD      = 1'b1;
                ALUSrcD   = 1'b1;
                ImmSrcD   = `IMM_I;
            end
        end

        default: ;
    endcase
end

endmodule
