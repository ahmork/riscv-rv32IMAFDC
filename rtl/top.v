`include "riscv_defs.vh"
// =============================================================================
// top -- 5-stage pipelined RV32IMAFDC processor
//
// Pipeline:  Fetch -> Decode -> Execute -> Memory -> Writeback, with a Hazard Unit
// (forwarding, stalls, flushes). Signal names follow the Harris & Harris pipeline
// diagram: <Name><Stage>, e.g. PCF, InstrD, RD1E, ALUResultM, ResultW.
//
// ISA: RV32I, M (mul/div), A (LR/SC/AMO), F, D, C, plus Zicsr for fflags/frm/fcsr.
// rst_n is active low and synchronous.
// =============================================================================
module top#(
    parameter [31:0] RESET_PC = 32'h0
)(
    input wire clk,
    input wire rst_n
);

// ============================== Fetch ========================================

wire [31:0] PCF, PCNextF, PCPlus4F, PCTargetE;
wire [31:0] FetchWindowF;       // 32 bits starting at PCF (may hold a 16-bit instruction)
wire [31:0] InstrExpandedF;     // FetchWindowF[15:0] expanded to 32 bits
wire [31:0] InstrF;
wire        IsCompressedF;
wire        PCSrcE, StallF;

mux2 #(.WIDTH(32)) u_pc_mux (
    .sel(PCSrcE),
    .i0(PCPlus4F),
    .i1(PCTargetE),
    .out(PCNextF)
);

pc_reg #(.RESET_PC(RESET_PC)) u_pc_reg (
    .clk(clk),
    .rst_n(rst_n),
    .StallF(StallF),
    .PCNextF(PCNextF),
    .PCF(PCF)
);

instruction_memory #(.ROM_BASE(RESET_PC)) u_instr_mem (
    .A(PCF),
    .RD(FetchWindowF)
);

// Compressed instructions have bits[1:0] != 2'b11 and are expanded to 32 bits here,
// so the rest of the pipeline only ever sees 32-bit instructions.
assign IsCompressedF = (FetchWindowF[1:0] != 2'b11);

rvc_decomp u_rvc_decomp (
    .ci(FetchWindowF[15:0]),
    .instr(InstrExpandedF),
    .illegal()
);

assign InstrF = IsCompressedF ? InstrExpandedF : FetchWindowF;

// PCPlus4F is PC+2 for a compressed instruction. It is also the JAL/JALR link value.
adder u_pc_plus_adder (
    .a(PCF),
    .b(IsCompressedF ? 32'd2 : 32'd4),
    .sum(PCPlus4F)
);

// ============================ IF/ID register =================================

wire [31:0] InstrD, PCD, PCPlus4D;
wire        StallD, FlushD;

if_id_reg u_if_id (
    .clk(clk),
    .rst_n(rst_n),
    .StallD(StallD),
    .FlushD(FlushD),
    .InstrF(InstrF),
    .PCF(PCF),
    .PCPlus4F(PCPlus4F),
    .InstrD(InstrD),
    .PCD(PCD),
    .PCPlus4D(PCPlus4D)
);

// ============================== Decode =======================================

wire [4:0]  Rs1D, Rs2D, Rs3D, RdD, RdW;
wire [31:0] RD1D, RD2D, ImmExtD, ResultW;
wire [3:0]  ALUControlD;
wire [2:0]  ImmSrcD;
wire [1:0]  ResultSrcD, ALUSrcAD;
wire        RegWriteD, MemWriteD, JumpD, BranchD, ALUSrcD, JalrD, RegWriteW;
wire        MulDivD, AtomicD;
wire        FRegWriteD, FPValidD, IsFMAD, FMemWriteD, FPIntD, CSRD, FFmtD;
wire        FUse1D, FUse2D, FUse3D;
wire [63:0] FRD1D, FRD2D, FRD3D;

assign Rs1D = InstrD[19:15];
assign Rs2D = InstrD[24:20];
assign Rs3D = InstrD[31:27];    // third source register of FMA instructions
assign RdD  = InstrD[11:7];

control_unit u_control_unit (
    .op(InstrD[6:0]),
    .funct3(InstrD[14:12]),
    .funct7(InstrD[31:25]),
    .RegWriteD(RegWriteD),
    .ResultSrcD(ResultSrcD),
    .MemWriteD(MemWriteD),
    .JumpD(JumpD),
    .BranchD(BranchD),
    .ALUControlD(ALUControlD),
    .ALUSrcD(ALUSrcD),
    .ImmSrcD(ImmSrcD),
    .ALUSrcAD(ALUSrcAD),
    .JalrD(JalrD),
    .MulDivD(MulDivD),
    .AtomicD(AtomicD),
    .FRegWriteD(FRegWriteD),
    .FPValidD(FPValidD),
    .IsFMAD(IsFMAD),
    .FMemWriteD(FMemWriteD),
    .FPIntD(FPIntD),
    .CSRD(CSRD),
    .FFmtD(FFmtD),
    .FUse1D(FUse1D),
    .FUse2D(FUse2D),
    .FUse3D(FUse3D)
);

register_file u_reg_file (
    .clk(clk),
    .rst_n(rst_n),
    .WE3(RegWriteW),
    .A1(Rs1D),
    .A2(Rs2D),
    .A3(RdW),
    .WD3(ResultW),
    .RD1(RD1D),
    .RD2(RD2D)
);

// Floating-point register file f0-f31 (64-bit, three read ports, f0 is a real register)
wire        FRegWriteW, FFmtW, FPValidW;
wire [63:0] FResultW;

fp_register_file u_fp_reg_file (
    .clk(clk),
    .rst_n(rst_n),
    .raddr1(Rs1D), .raddr2(Rs2D), .raddr3(Rs3D),
    .rdata1(FRD1D), .rdata2(FRD2D), .rdata3(FRD3D),
    .we(FRegWriteW),
    .waddr(RdW),
    .wdata(FResultW),
    .wfmt(FFmtW)
);

extend u_extend (
    .InstrD(InstrD),
    .ImmSrcD(ImmSrcD),
    .ImmExtD(ImmExtD)
);

// ============================ ID/EX register =================================

wire [31:0] RD1E, RD2E, PCE, ImmExtE, PCPlus4E;
wire [4:0]  Rs1E, Rs2E, Rs3E, RdE;
wire [3:0]  ALUControlE;
wire [2:0]  Funct3E;
wire [4:0]  Funct5E;
wire [6:0]  Funct7E;
wire [1:0]  ResultSrcE, ALUSrcAE, FMAVarE;
wire        RegWriteE, MemWriteE, JumpE, BranchE, ALUSrcE, JalrE, FlushE, StallE;
wire        MulDivE, AtomicE;
wire        FRegWriteE, FPValidE, IsFMAE, FMemWriteE, FPIntE, CSRE, FFmtE;
wire [63:0] FRD1E, FRD2E, FRD3E;

id_ex_reg u_id_ex (
    .clk(clk),
    .rst_n(rst_n),
    .FlushE(FlushE),
    .StallE(StallE),
    // control, Decode
    .RegWriteD(RegWriteD), .ResultSrcD(ResultSrcD), .MemWriteD(MemWriteD),
    .JumpD(JumpD), .BranchD(BranchD), .ALUControlD(ALUControlD),
    .ALUSrcAD(ALUSrcAD), .JalrD(JalrD), .ALUSrcD(ALUSrcD),
    .MulDivD(MulDivD), .Funct3D(InstrD[14:12]),
    .AtomicD(AtomicD), .Funct5D(InstrD[31:27]),
    .FRegWriteD(FRegWriteD), .FPValidD(FPValidD), .IsFMAD(IsFMAD), .FMemWriteD(FMemWriteD),
    .FPIntD(FPIntD), .CSRD(CSRD), .FFmtD(FFmtD),
    .FMAVarD(InstrD[3:2]),          // FMADD/FMSUB/FNMSUB/FNMADD = opcode[3:2]
    .Funct7D(InstrD[31:25]),
    .Rs3D(Rs3D),
    .FRD1D(FRD1D), .FRD2D(FRD2D), .FRD3D(FRD3D),
    // data, Decode
    .RD1D(RD1D), .RD2D(RD2D), .PCD(PCD), .ImmExtD(ImmExtD), .PCPlus4D(PCPlus4D),
    .Rs1D(Rs1D), .Rs2D(Rs2D), .RdD(RdD),
    // control, Execute
    .RegWriteE(RegWriteE), .ResultSrcE(ResultSrcE), .MemWriteE(MemWriteE),
    .JumpE(JumpE), .BranchE(BranchE), .ALUControlE(ALUControlE),
    .ALUSrcAE(ALUSrcAE), .JalrE(JalrE), .ALUSrcE(ALUSrcE),
    .MulDivE(MulDivE), .Funct3E(Funct3E),
    .AtomicE(AtomicE), .Funct5E(Funct5E),
    .FRegWriteE(FRegWriteE), .FPValidE(FPValidE), .IsFMAE(IsFMAE), .FMemWriteE(FMemWriteE),
    .FPIntE(FPIntE), .CSRE(CSRE), .FFmtE(FFmtE), .FMAVarE(FMAVarE),
    .Funct7E(Funct7E), .Rs3E(Rs3E),
    .FRD1E(FRD1E), .FRD2E(FRD2E), .FRD3E(FRD3E),
    // data, Execute
    .RD1E(RD1E), .RD2E(RD2E), .PCE(PCE), .ImmExtE(ImmExtE), .PCPlus4E(PCPlus4E),
    .Rs1E(Rs1E), .Rs2E(Rs2E), .RdE(RdE)
);

// ============================== Execute ======================================

wire [31:0] SrcAE, SrcBE, WriteDataE, ALUInAE, ALUOutE, ALUResultE;
wire [31:0] ALUResultM, ALUResultFinalM;
wire [31:0] MulDivResultE;
wire [1:0]  ForwardAE, ForwardBE;
wire        ZeroE, MulDivBusyE;
wire [63:0] FPResultM;
wire [1:0]  FForwardAE, FForwardBE, FForwardCE;

// Integer forwarding: register file value / ResultW / ALUResultFinalM
mux4 #(.WIDTH(32)) u_fwd_mux_a (
    .sel(ForwardAE),
    .i0(RD1E),
    .i1(ResultW),
    .i2(ALUResultFinalM),
    .i3(32'b0),
    .out(SrcAE)
);

mux4 #(.WIDTH(32)) u_fwd_mux_b (
    .sel(ForwardBE),
    .i0(RD2E),
    .i1(ResultW),
    .i2(ALUResultFinalM),
    .i3(32'b0),
    .out(WriteDataE)
);

mux2 #(.WIDTH(32)) u_alu_src_mux (
    .sel(ALUSrcE),
    .i0(WriteDataE),
    .i1(ImmExtE),
    .out(SrcBE)
);

// ALU operand A: rs1, PC (AUIPC) or zero (LUI)
assign ALUInAE = (ALUSrcAE == `SRCA_PC)   ? PCE :
                 (ALUSrcAE == `SRCA_ZERO) ? 32'b0 : SrcAE;

alu u_alu (
    .SrcAE(ALUInAE),
    .SrcBE(SrcBE),
    .ALUControlE(ALUControlE),
    .ZeroE(ZeroE),
    .ALUOutE(ALUOutE)
);

mul_div u_mul_div (
    .clk(clk),
    .rst_n(rst_n),
    .MulDivE(MulDivE),
    .funct3(Funct3E),
    .a(SrcAE),
    .b(WriteDataE),
    .result(MulDivResultE),
    .busy(MulDivBusyE),
    .done()
);

// Floating-point forwarding (separate muxes: FP values are 64 bits wide)
wire [63:0] FSrcAE, FSrcBE, FSrcCE;
mux4 #(.WIDTH(64)) u_ffwd_mux_a (.sel(FForwardAE), .i0(FRD1E), .i1(FResultW), .i2(FPResultM), .i3(64'b0), .out(FSrcAE));
mux4 #(.WIDTH(64)) u_ffwd_mux_b (.sel(FForwardBE), .i0(FRD2E), .i1(FResultW), .i2(FPResultM), .i3(64'b0), .out(FSrcBE));
mux4 #(.WIDTH(64)) u_ffwd_mux_c (.sel(FForwardCE), .i0(FRD3E), .i1(FResultW), .i2(FPResultM), .i3(64'b0), .out(FSrcCE));

wire [2:0]  FRM;
wire [63:0] FPResultE;
wire [31:0] FPIntResultE;
wire        FPWritesIntE, FPBusyE, FPResultValidE;
wire [4:0]  FPFlagsE;

fpu_top u_fpu (
    .clk(clk), .rst_n(rst_n),
    .funct7(Funct7E), .rs2_field(Rs2E), .funct3(Funct3E),
    .fcsr_frm(FRM),
    .valid(FPValidE), .is_fma_op(IsFMAE), .fma_variant(FMAVarE),
    .op_a(FSrcAE), .op_b(FSrcBE), .op_c(FSrcCE),
    .int_op_a(SrcAE),
    .fp_result(FPResultE), .int_result(FPIntResultE),
    .writes_int_rf(FPWritesIntE), .busy(FPBusyE), .result_valid(FPResultValidE),
    .fflags_out(FPFlagsE)
);

// fflags / frm / fcsr, accessed by CSR instructions in Execute
wire [4:0]  FFlagsW;
wire [31:0] CSRReadDataE;

fcsr_unit u_fcsr (
    .clk(clk), .rst_n(rst_n),
    .CSRE(CSRE), .Funct3E(Funct3E), .CSRAddrE(ImmExtE[11:0]),
    .CSRSrcE(Funct3E[2] ? {27'b0, Rs1E} : SrcAE),
    .Rs1NonZeroE(Rs1E != 5'b0),
    .FFlagsW(FFlagsW),
    .FRM(FRM), .CSRReadData(CSRReadDataE)
);

// Integer result of the Execute stage
assign ALUResultE = CSRE   ? CSRReadDataE  :
                    FPIntE ? FPIntResultE  :
                    MulDivE ? MulDivResultE : ALUOutE;

// Branch / jump resolution
wire [31:0] BranchTargetE;
adder u_branch_adder (
    .a(PCE),
    .b(ImmExtE),
    .sum(BranchTargetE)
);

// JALR target is (rs1 + imm) & ~1, taken from the ALU
assign PCTargetE = JalrE ? {ALUOutE[31:1], 1'b0} : BranchTargetE;

wire EqualE     = (SrcAE == WriteDataE);
wire LessThanE  = ($signed(SrcAE) < $signed(WriteDataE));
wire LessThanUE = (SrcAE < WriteDataE);
reg  BranchCondE;
always @(*) begin
    case (Funct3E)
        3'b000:  BranchCondE = EqualE;        // BEQ
        3'b001:  BranchCondE = !EqualE;       // BNE
        3'b100:  BranchCondE = LessThanE;     // BLT
        3'b101:  BranchCondE = !LessThanE;    // BGE
        3'b110:  BranchCondE = LessThanUE;    // BLTU
        3'b111:  BranchCondE = !LessThanUE;   // BGEU
        default: BranchCondE = 1'b0;
    endcase
end

assign PCSrcE = (BranchCondE && BranchE) || JumpE;

// ============================ EX/MEM register ================================

wire [31:0] WriteDataM, PCPlus4M;
wire [1:0]  ResultSrcM;
wire [4:0]  RdM;
wire        RegWriteM, MemWriteM, AtomicM;
wire [2:0]  Funct3M;
wire [4:0]  Funct5M;
wire        FRegWriteM, FMemWriteM, FFmtM, FPValidM;
wire [4:0]  FFlagsM;
wire [63:0] FWriteDataM;

ex_mem_reg u_ex_mem (
    .clk(clk),
    .rst_n(rst_n),
    .BubbleM(StallE),       // Execute is frozen on a multi-cycle op: insert a bubble
    .RegWriteE(RegWriteE), .ResultSrcE(ResultSrcE), .MemWriteE(MemWriteE),
    .Funct3E(Funct3E), .AtomicE(AtomicE), .Funct5E(Funct5E),
    .ALUResultE(ALUResultE), .WriteDataE(WriteDataE), .PCPlus4E(PCPlus4E), .RdE(RdE),
    .FRegWriteE(FRegWriteE), .FMemWriteE(FMemWriteE), .FFmtE(FFmtE), .FPValidE(FPValidE),
    .FFlagsE(FPFlagsE), .FPResultE(FPResultE), .FWriteDataE(FSrcBE),
    .RegWriteM(RegWriteM), .ResultSrcM(ResultSrcM), .MemWriteM(MemWriteM),
    .Funct3M(Funct3M), .AtomicM(AtomicM), .Funct5M(Funct5M),
    .ALUResultM(ALUResultM), .WriteDataM(WriteDataM), .PCPlus4M(PCPlus4M), .RdM(RdM),
    .FRegWriteM(FRegWriteM), .FMemWriteM(FMemWriteM), .FFmtM(FFmtM), .FPValidM(FPValidM),
    .FFlagsM(FFlagsM), .FPResultM(FPResultM), .FWriteDataM(FWriteDataM)
);

// =============================== Memory ======================================

wire [31:0] ReadDataM, AtomicWriteDataM, AtomicResultM, DMemWriteDataM;
wire [63:0] ReadData64M;
wire        AtomicMemWriteM, DMemWriteM;

wire FSWriteM = FMemWriteM & ~FFmtM;    // FSW: store f[rs2][31:0]
wire FSDWriteM = FMemWriteM & FFmtM;    // FSD: store f[rs2]

data_memory u_data_mem (
    .clk(clk),
    .WE(DMemWriteM | FSWriteM),
    .A(ALUResultM),
    .WD(FSWriteM ? FWriteDataM[31:0] : DMemWriteDataM),
    .RD(ReadDataM),
    .WE64(FSDWriteM),
    .WD64(FWriteDataM),
    .RD64(ReadData64M)
);

amo_unit u_amo (
    .clk(clk),
    .rst_n(rst_n),
    .AtomicM(AtomicM),
    .Funct5M(Funct5M),
    .AddrM(ALUResultM),
    .WriteDataM(WriteDataM),
    .ReadDataM(ReadDataM),
    .AtomicMemWriteM(AtomicMemWriteM),
    .AtomicWriteDataM(AtomicWriteDataM),
    .AtomicResultM(AtomicResultM)
);

assign DMemWriteM = MemWriteM | AtomicMemWriteM;

// Byte / halfword stores: read-modify-write of the addressed word
wire [1:0] ByteOffsetM = ALUResultM[1:0];
reg  [31:0] StoreWordM;
always @(*) begin
    case (Funct3M[1:0])
        2'b00: case (ByteOffsetM)                                            // SB
                   2'b00:   StoreWordM = {ReadDataM[31:8],  WriteDataM[7:0]};
                   2'b01:   StoreWordM = {ReadDataM[31:16], WriteDataM[7:0], ReadDataM[7:0]};
                   2'b10:   StoreWordM = {ReadDataM[31:24], WriteDataM[7:0], ReadDataM[15:0]};
                   default: StoreWordM = {WriteDataM[7:0], ReadDataM[23:0]};
               endcase
        2'b01:   StoreWordM = ByteOffsetM[1] ? {WriteDataM[15:0], ReadDataM[15:0]}   // SH
                                             : {ReadDataM[31:16], WriteDataM[15:0]};
        default: StoreWordM = WriteDataM;                                            // SW
    endcase
end

assign DMemWriteDataM = AtomicM ? AtomicWriteDataM : StoreWordM;

// Byte / halfword loads: select the lane, then sign- or zero-extend
reg [31:0] LoadDataM;
reg [7:0]  LoadByteM;
reg [15:0] LoadHalfM;
always @(*) begin
    LoadByteM = ReadDataM[8*ByteOffsetM +: 8];
    LoadHalfM = ByteOffsetM[1] ? ReadDataM[31:16] : ReadDataM[15:0];
    case (Funct3M)
        3'b000:  LoadDataM = {{24{LoadByteM[7]}},  LoadByteM};   // LB
        3'b001:  LoadDataM = {{16{LoadHalfM[15]}}, LoadHalfM};   // LH
        3'b100:  LoadDataM = {24'b0, LoadByteM};                 // LBU
        3'b101:  LoadDataM = {16'b0, LoadHalfM};                 // LHU
        default: LoadDataM = ReadDataM;                          // LW, AMO
    endcase
end

assign ALUResultFinalM = AtomicM ? AtomicResultM : ALUResultM;

// FLW/FLD data (single precision is NaN-boxed) or the FPU result, so that
// MEM/WB and the Writeback forwarding path carry one FP value.
wire [63:0] FMemDataM = FFmtM ? ReadData64M : {32'hFFFFFFFF, ReadDataM};
wire [63:0] FResultM  = (FRegWriteM & ResultSrcM[0]) ? FMemDataM : FPResultM;

// ============================ MEM/WB register ================================

wire [31:0] ALUResultW, ReadDataW, PCPlus4W;
wire [1:0]  ResultSrcW;

mem_wb_reg u_mem_wb (
    .clk(clk),
    .rst_n(rst_n),
    .RegWriteM(RegWriteM), .ResultSrcM(ResultSrcM),
    .ALUResultM(ALUResultFinalM), .ReadDataM(LoadDataM), .PCPlus4M(PCPlus4M), .RdM(RdM),
    .FRegWriteM(FRegWriteM), .FFmtM(FFmtM), .FPValidM(FPValidM),
    .FFlagsM(FFlagsM), .FResultM(FResultM),
    .RegWriteW(RegWriteW), .ResultSrcW(ResultSrcW),
    .ALUResultW(ALUResultW), .ReadDataW(ReadDataW), .PCPlus4W(PCPlus4W), .RdW(RdW),
    .FRegWriteW(FRegWriteW), .FFmtW(FFmtW), .FPValidW(FPValidW),
    .FFlagsW(FFlagsW), .FResultW(FResultW)
);

// ============================== Writeback ====================================

mux4 #(.WIDTH(32)) u_result_mux (
    .sel(ResultSrcW),
    .i0(ALUResultW),
    .i1(ReadDataW),
    .i2(PCPlus4W),
    .i3(32'b0),
    .out(ResultW)
);

// ============================== Hazard Unit ==================================

hazard_unit u_hazard_unit (
    .Rs1D(Rs1D), .Rs2D(Rs2D), .Rs3D(Rs3D),
    .Rs1E(Rs1E), .Rs2E(Rs2E), .Rs3E(Rs3E), .RdE(RdE),
    .ResultSrcE0(ResultSrcE[0]),
    .RdM(RdM), .RegWriteM(RegWriteM),
    .RdW(RdW), .RegWriteW(RegWriteW),
    .PCSrcE(PCSrcE),
    .MulDivBusyE(MulDivBusyE),
    .FRegWriteE(FRegWriteE), .FRegWriteM(FRegWriteM), .FRegWriteW(FRegWriteW),
    .FUse1D(FUse1D), .FUse2D(FUse2D), .FUse3D(FUse3D),
    .CSRD(CSRD),
    .FPValidE(FPValidE), .FPValidM(FPValidM), .FPValidW(FPValidW),
    .FPBusyE(FPBusyE),
    .ForwardAE(ForwardAE), .ForwardBE(ForwardBE),
    .FForwardAE(FForwardAE), .FForwardBE(FForwardBE), .FForwardCE(FForwardCE),
    .StallF(StallF), .StallD(StallD), .StallE(StallE),
    .FlushE(FlushE), .FlushD(FlushD)
);

endmodule
