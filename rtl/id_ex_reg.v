// ID/EX pipeline register. FlushE clears it (bubble); StallE holds it while Execute is busy.
module id_ex_reg(
    input wire clk,rst_n,FlushE,
    input wire StallE,
    
    input wire RegWriteD,
    input wire [1:0] ResultSrcD,
    input wire MemWriteD,
    input wire JumpD,
    input wire BranchD,
    input wire [3:0] ALUControlD,
    input wire [1:0] ALUSrcAD,
    input wire JalrD,
    input wire ALUSrcD,
    input wire MulDivD,
    input wire [2:0] Funct3D,
    input wire AtomicD,
    input wire [4:0] Funct5D,

    input wire FRegWriteD, FPValidD, IsFMAD, FMemWriteD, FPIntD, CSRD, FFmtD,
    input wire [1:0] FMAVarD,
    input wire [6:0] Funct7D,
    input wire [4:0] Rs3D,
    input wire [63:0] FRD1D, FRD2D, FRD3D,

    input wire [31:0] RD1D,RD2D,PCD,ImmExtD,PCPlus4D,
    input wire [4:0] Rs1D,Rs2D,RdD,

    output reg RegWriteE,
    output reg [1:0] ResultSrcE,
    output reg MemWriteE,
    output reg JumpE,
    output reg BranchE,
    output reg [3:0] ALUControlE,
    output reg [1:0] ALUSrcAE,
    output reg JalrE,
    output reg ALUSrcE,
    output reg MulDivE,
    output reg [2:0] Funct3E,
    output reg AtomicE,
    output reg [4:0] Funct5E,

    output reg FRegWriteE, FPValidE, IsFMAE, FMemWriteE, FPIntE, CSRE, FFmtE,
    output reg [1:0] FMAVarE,
    output reg [6:0] Funct7E,
    output reg [4:0] Rs3E,
    output reg [63:0] FRD1E, FRD2E, FRD3E,
    
    output reg [31:0] RD1E,RD2E,PCE,ImmExtE,PCPlus4E,
    output reg [4:0] Rs1E,Rs2E,RdE
);

always@(posedge clk) begin
    if(!rst_n||FlushE)begin
        RegWriteE <=1'b0;
        ResultSrcE <=2'b00;
        MemWriteE <=1'b0;
        JumpE <=1'b0;
        BranchE <=1'b0;
        ALUControlE <=4'b0000; ALUSrcAE<=2'b00; JalrE<=1'b0;
        ALUSrcE <=1'b0;
        MulDivE<=1'b0;
        Funct3E<=3'b000;
        AtomicE<=1'b0;
        Funct5E<=5'b00000;

        FRegWriteE<=1'b0; FPValidE<=1'b0; IsFMAE<=1'b0; FMemWriteE<=1'b0;
        FPIntE<=1'b0; CSRE<=1'b0; FFmtE<=1'b0; FMAVarE<=2'b00;
        Funct7E<=7'b0; Rs3E<=5'b0;
        FRD1E<=64'b0; FRD2E<=64'b0; FRD3E<=64'b0;

        RD1E <=32'b0;
        RD2E <=32'b0;
        PCE <=32'b0;
        ImmExtE <=32'b0;
        PCPlus4E <=32'b0;
        Rs1E <=5'b0;
        Rs2E <=5'b0;
        RdE <=5'b0;
end
    else if(!StallE) begin
        RegWriteE <=RegWriteD;
        ResultSrcE <=ResultSrcD;
        MemWriteE <=MemWriteD;
        JumpE <=JumpD;
        BranchE <=BranchD;
        ALUControlE <=ALUControlD; ALUSrcAE<=ALUSrcAD; JalrE<=JalrD;
        ALUSrcE <=ALUSrcD;
        MulDivE<=MulDivD;
        Funct3E<=Funct3D;
        AtomicE<=AtomicD;
        Funct5E<=Funct5D;

        FRegWriteE<=FRegWriteD; FPValidE<=FPValidD; IsFMAE<=IsFMAD; FMemWriteE<=FMemWriteD;
        FPIntE<=FPIntD; CSRE<=CSRD; FFmtE<=FFmtD; FMAVarE<=FMAVarD;
        Funct7E<=Funct7D; Rs3E<=Rs3D;
        FRD1E<=FRD1D; FRD2E<=FRD2D; FRD3E<=FRD3D;

        RD1E <=RD1D;
        RD2E <=RD2D;
        PCE <=PCD;
        ImmExtE <=ImmExtD;
        PCPlus4E <=PCPlus4D;
        Rs1E <=Rs1D;
        Rs2E <=Rs2D;
        RdE <=RdD;
    end
end
endmodule
