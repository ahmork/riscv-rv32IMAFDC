// Hazard unit: data forwarding, load-use / CSR / multi-cycle stalls, and branch flushes.
module hazard_unit (
    input  wire [4:0] Rs1D, Rs2D, Rs3D,
    input  wire [4:0] Rs1E, Rs2E, Rs3E, RdE,
    input  wire       ResultSrcE0,        // instruction in Execute is a load
    input  wire [4:0] RdM,
    input  wire       RegWriteM,
    input  wire [4:0] RdW,
    input  wire       RegWriteW,
    input  wire       PCSrcE,
    input  wire       MulDivBusyE,

    input  wire       FRegWriteE, FRegWriteM, FRegWriteW,   // producer writes the FP register file
    input  wire       FUse1D, FUse2D, FUse3D,               // Decode instruction reads f[rs1]/f[rs2]/f[rs3]
    input  wire       CSRD,                                 // CSR instruction in Decode
    input  wire       FPValidE, FPValidM, FPValidW,         // FP op (may raise fflags) in E / M / W
    input  wire       FPBusyE,                              // FDIV/FSQRT running in Execute

    output reg  [1:0] ForwardAE, ForwardBE,
    output reg  [1:0] FForwardAE, FForwardBE, FForwardCE,
    output wire       StallF, StallD, StallE,
    output wire       FlushE, FlushD
);

`include "riscv_defs.vh"

// ---- Integer forwarding (x0 is never forwarded) ----
always @(*) begin
    if ((Rs1E == RdM) && RegWriteM && (Rs1E != 5'b0))
        ForwardAE = `FWD_M;
    else if ((Rs1E == RdW) && RegWriteW && (Rs1E != 5'b0))
        ForwardAE = `FWD_W;
    else
        ForwardAE = `FWD_NONE;
end

always @(*) begin
    if ((Rs2E == RdM) && RegWriteM && (Rs2E != 5'b0))
        ForwardBE = `FWD_M;
    else if ((Rs2E == RdW) && RegWriteW && (Rs2E != 5'b0))
        ForwardBE = `FWD_W;
    else
        ForwardBE = `FWD_NONE;
end

// ---- FP forwarding (f0 is a normal register, so there is no x0-style exclusion) ----
always @(*) begin
    if ((Rs1E == RdM) && FRegWriteM)      FForwardAE = `FWD_M;
    else if ((Rs1E == RdW) && FRegWriteW) FForwardAE = `FWD_W;
    else                                  FForwardAE = `FWD_NONE;
end

always @(*) begin
    if ((Rs2E == RdM) && FRegWriteM)      FForwardBE = `FWD_M;
    else if ((Rs2E == RdW) && FRegWriteW) FForwardBE = `FWD_W;
    else                                  FForwardBE = `FWD_NONE;
end

always @(*) begin
    if ((Rs3E == RdM) && FRegWriteM)      FForwardCE = `FWD_M;
    else if ((Rs3E == RdW) && FRegWriteW) FForwardCE = `FWD_W;
    else                                  FForwardCE = `FWD_NONE;
end

// ---- Stalls ----
// Integer load in Execute feeding Decode (FLW/FLD write the FP register file, so excluded)
wire LwStall = ResultSrcE0 && !FRegWriteE && ((RdE == Rs1D) || (RdE == Rs2D)) && (RdE != 5'b0);

// FP load in Execute feeding an FP-reading instruction in Decode
wire FlwStall = ResultSrcE0 && FRegWriteE &&
                ((FUse1D && RdE == Rs1D) || (FUse2D && RdE == Rs2D) || (FUse3D && RdE == Rs3D));

// A CSR access must see all older FP flags committed, and must not change frm
// underneath an FP operation that is still in flight.
wire CSRStall = CSRD && (FPValidE || FPValidM || FPValidW);

wire DataStall = LwStall | FlwStall | CSRStall;
wire ExecBusy  = MulDivBusyE | FPBusyE;     // multi-cycle MUL/DIV/FDIV/FSQRT in Execute

assign StallF = DataStall | ExecBusy;
assign StallD = DataStall | ExecBusy;
assign StallE = ExecBusy;                   // freeze ID/EX while Execute is busy

// ---- Flushes ----
assign FlushD = PCSrcE;
// A frozen Execute stage must never be flushed: its instruction is still computing.
assign FlushE = (DataStall || PCSrcE) && !ExecBusy;

endmodule
