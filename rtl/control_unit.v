// Control unit (Decode stage): main decoder + ALU decoder.
module control_unit (
    input  wire [6:0] op,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,

    output wire       RegWriteD,
    output wire [1:0] ResultSrcD,
    output wire       MemWriteD,
    output wire       JumpD,
    output wire       BranchD,
    output wire [3:0] ALUControlD,
    output wire       ALUSrcD,
    output wire [2:0] ImmSrcD,
    output wire [1:0] ALUSrcAD,
    output wire       JalrD,
    output wire       MulDivD,
    output wire       AtomicD,

    output wire       FRegWriteD,
    output wire       FPValidD,
    output wire       IsFMAD,
    output wire       FMemWriteD,
    output wire       FPIntD,
    output wire       CSRD,
    output wire       FFmtD,
    output wire       FUse1D,
    output wire       FUse2D,
    output wire       FUse3D
);

wire [1:0] ALUOpD;

main_decoder u_main_decoder (
    .op(op), .funct7(funct7), .funct3(funct3),
    .RegWriteD(RegWriteD), .ResultSrcD(ResultSrcD), .MemWriteD(MemWriteD),
    .JumpD(JumpD), .BranchD(BranchD), .ImmSrcD(ImmSrcD), .ALUSrcD(ALUSrcD),
    .ALUOpD(ALUOpD), .ALUSrcAD(ALUSrcAD), .JalrD(JalrD),
    .MulDivD(MulDivD), .AtomicD(AtomicD),
    .FRegWriteD(FRegWriteD), .FPValidD(FPValidD), .IsFMAD(IsFMAD),
    .FMemWriteD(FMemWriteD), .FPIntD(FPIntD), .CSRD(CSRD), .FFmtD(FFmtD),
    .FUse1D(FUse1D), .FUse2D(FUse2D), .FUse3D(FUse3D)
);

alu_decoder u_alu_decoder (
    .op_5(op[5]),
    .funct3(funct3),
    .funct7_5(funct7[5]),
    .ALUOpD(ALUOpD),
    .ALUControlD(ALUControlD)
);

endmodule
