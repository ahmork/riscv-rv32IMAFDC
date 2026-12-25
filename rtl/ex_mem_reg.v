// EX/MEM pipeline register. BubbleM inserts a bubble while Execute is frozen on a multi-cycle op.
module ex_mem_reg(
    input wire clk, rst_n,
    input wire BubbleM,

    input wire RegWriteE,
    input wire [1:0] ResultSrcE,
    input wire MemWriteE,
    input wire [31:0] ALUResultE,
    input wire [31:0] WriteDataE,
    input wire [31:0] PCPlus4E,
    input wire [4:0] RdE,
    input wire [2:0] Funct3E,
    input wire AtomicE,
    input wire [4:0] Funct5E,

    input wire FRegWriteE, FMemWriteE, FFmtE, FPValidE,
    input wire [4:0]  FFlagsE,
    input wire [63:0] FPResultE,
    input wire [63:0] FWriteDataE,

    output reg RegWriteM,
    output reg [1:0] ResultSrcM,
    output reg MemWriteM,
    output reg [31:0] ALUResultM,
    output reg [31:0] WriteDataM,
    output reg [31:0] PCPlus4M,
    output reg [4:0] RdM,
    output reg [2:0] Funct3M,
    output reg AtomicM,
    output reg [4:0] Funct5M,

    output reg FRegWriteM, FMemWriteM, FFmtM, FPValidM,
    output reg [4:0]  FFlagsM,
    output reg [63:0] FPResultM,
    output reg [63:0] FWriteDataM
);

always@(posedge clk)begin
    if(!rst_n || BubbleM) begin
        RegWriteM <=1'b0;
        ResultSrcM <=2'b00;
        MemWriteM <=1'b0;
        ALUResultM <=32'b0;
        WriteDataM <=32'b0;
        PCPlus4M <=32'b0;
        RdM <=5'b0;
        Funct3M<=3'b000;
        AtomicM<=1'b0;
        Funct5M<=5'b00000;
        FRegWriteM<=1'b0; FMemWriteM<=1'b0; FFmtM<=1'b0; FPValidM<=1'b0;
        FFlagsM<=5'b0; FPResultM<=64'b0; FWriteDataM<=64'b0;
    end

    else begin
        RegWriteM <=RegWriteE;
        ResultSrcM <=ResultSrcE;
        MemWriteM <=MemWriteE;
        ALUResultM <=ALUResultE;
        WriteDataM <=WriteDataE;
        PCPlus4M <=PCPlus4E;
        RdM <=RdE;
        Funct3M<=Funct3E;
        AtomicM<=AtomicE;
        Funct5M<=Funct5E;
        FRegWriteM<=FRegWriteE; FMemWriteM<=FMemWriteE; FFmtM<=FFmtE; FPValidM<=FPValidE;
        FFlagsM<=FFlagsE; FPResultM<=FPResultE; FWriteDataM<=FWriteDataE;
    end 
end
endmodule
