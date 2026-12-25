// MEM/WB pipeline register.
module mem_wb_reg(
    input wire clk,rst_n,

    input wire RegWriteM,
    input wire [1:0] ResultSrcM,
    input wire [31:0] ALUResultM,
    input wire [31:0] ReadDataM,
    input wire [31:0] PCPlus4M,
    input wire [4:0] RdM,

    input wire FRegWriteM, FFmtM, FPValidM,
    input wire [4:0]  FFlagsM,
    input wire [63:0] FResultM,

    output reg RegWriteW,
    output reg [1:0] ResultSrcW,
    output reg [31:0] ALUResultW,
    output reg [31:0] ReadDataW,
    output reg [31:0] PCPlus4W,
    output reg [4:0] RdW,

    output reg FRegWriteW, FFmtW, FPValidW,
    output reg [4:0]  FFlagsW,
    output reg [63:0] FResultW
);

always@(posedge clk)begin
    if(!rst_n)begin
    RegWriteW <= 1'b0;
    ResultSrcW <= 2'b00;
    ALUResultW <= 32'b0;
    ReadDataW <= 32'b0;
    PCPlus4W <= 32'b0;
    RdW <= 5'b0;
    FRegWriteW <= 1'b0; FFmtW <= 1'b0; FPValidW <= 1'b0; FFlagsW <= 5'b0; FResultW <= 64'b0;
    end
    
    else begin
    RegWriteW <= RegWriteM;
    ResultSrcW <= ResultSrcM;
    ALUResultW <= ALUResultM;
    ReadDataW <= ReadDataM;
    PCPlus4W <= PCPlus4M;
    RdW <= RdM;
    FRegWriteW <= FRegWriteM; FFmtW <= FFmtM; FPValidW <= FPValidM; FFlagsW <= FFlagsM; FResultW <= FResultM;
    end
end
endmodule
