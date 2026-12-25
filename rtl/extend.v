// Immediate extension: ImmSrcD selects the instruction format.
`include "riscv_defs.vh"
module extend (
    input  wire [31:0] InstrD,
    input  wire [2:0]  ImmSrcD,
    output reg  [31:0] ImmExtD
);

always @(*) begin
    case (ImmSrcD)
        `IMM_I:  ImmExtD = {{20{InstrD[31]}}, InstrD[31:20]};
        `IMM_S:  ImmExtD = {{20{InstrD[31]}}, InstrD[31:25], InstrD[11:7]};
        `IMM_B:  ImmExtD = {{19{InstrD[31]}}, InstrD[31], InstrD[7], InstrD[30:25], InstrD[11:8], 1'b0};
        `IMM_J:  ImmExtD = {{11{InstrD[31]}}, InstrD[31], InstrD[19:12], InstrD[20], InstrD[30:21], 1'b0};
        `IMM_U:  ImmExtD = {InstrD[31:12], 12'b0};
        default: ImmExtD = 32'b0;
    endcase
end

endmodule
