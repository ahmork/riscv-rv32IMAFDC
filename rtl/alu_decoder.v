// ALU decoder: ALUOpD (from the main decoder) + funct3 + funct7[5] -> ALUControlD.
`include "riscv_defs.vh"
module alu_decoder (
    input  wire       op_5,
    input  wire [2:0] funct3,
    input  wire       funct7_5,
    input  wire [1:0] ALUOpD,
    output reg  [3:0] ALUControlD
);

always @(*) begin
    case (ALUOpD)
        `ALUOP_ADD:    ALUControlD = `ALU_ADD;
        `ALUOP_BRANCH: ALUControlD = `ALU_SUB;
        default: begin
            case (funct3)
                3'b000:  ALUControlD = (funct7_5 && op_5) ? `ALU_SUB : `ALU_ADD;
                3'b001:  ALUControlD = `ALU_SLL;
                3'b010:  ALUControlD = `ALU_SLT;
                3'b011:  ALUControlD = `ALU_SLTU;
                3'b100:  ALUControlD = `ALU_XOR;
                3'b101:  ALUControlD = funct7_5 ? `ALU_SRA : `ALU_SRL;
                3'b110:  ALUControlD = `ALU_OR;
                default: ALUControlD = `ALU_AND;
            endcase
        end
    endcase
end

endmodule
