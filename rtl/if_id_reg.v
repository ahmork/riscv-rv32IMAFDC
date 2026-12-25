// IF/ID pipeline register. FlushD clears it, StallD holds it.
module if_id_reg(
    input wire clk,rst_n,StallD,FlushD,
    input wire [31:0] InstrF,
    input wire [31:0] PCF,
    input wire [31:0] PCPlus4F,

    output reg [31:0]  InstrD,
    output reg [31:0]  PCD,
    output reg [31:0]  PCPlus4D
);

always@(posedge clk) begin
    if(!rst_n || FlushD) begin
    InstrD <=32'b0;
    PCD <=32'b0;
    PCPlus4D <=32'b0;
    end
else if (!StallD) begin
    InstrD <=InstrF;
    PCD<=PCF;
    PCPlus4D<=PCPlus4F;
    end
end 

endmodule
