// Integer ALU. ZeroE is high when the result is zero.
`include "riscv_defs.vh"
module alu (
    input  wire [31:0] SrcAE,
    input  wire [31:0] SrcBE,
    input  wire [3:0]  ALUControlE,
    output wire        ZeroE,
    output reg  [31:0] ALUOutE
);

always @(*) begin
    case (ALUControlE)
        `ALU_ADD:  ALUOutE = SrcAE + SrcBE;
        `ALU_SUB:  ALUOutE = SrcAE - SrcBE;
        `ALU_AND:  ALUOutE = SrcAE & SrcBE;
        `ALU_OR:   ALUOutE = SrcAE | SrcBE;
        `ALU_XOR:  ALUOutE = SrcAE ^ SrcBE;
        `ALU_SLT:  ALUOutE = ($signed(SrcAE) < $signed(SrcBE)) ? 32'b1 : 32'b0;
        `ALU_SLTU: ALUOutE = (SrcAE < SrcBE) ? 32'b1 : 32'b0;
        `ALU_SLL:  ALUOutE = SrcAE << SrcBE[4:0];
        `ALU_SRL:  ALUOutE = SrcAE >> SrcBE[4:0];
        `ALU_SRA:  ALUOutE = $signed(SrcAE) >>> SrcBE[4:0];
        default:   ALUOutE = 32'b0;
    endcase
end

assign ZeroE = (ALUOutE == 32'b0);

endmodule
