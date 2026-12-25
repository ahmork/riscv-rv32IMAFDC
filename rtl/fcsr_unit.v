// Floating-point CSRs: fflags (0x001), frm (0x002), fcsr (0x003).
//
// fflags[4:0] is sticky: the flags of every committed FP op are OR-ed in at Writeback.
// frm[2:0] is the dynamic rounding mode used by instructions with rm = 111.
// CSR instructions (csrrw/csrrs/csrrc and immediate forms) execute in the Execute
// stage. The hazard unit holds a CSR instruction in Decode while any FP op is in
// E/M/W, so the CSR always sees committed flags and frm never changes under an
// in-flight FP op.
// fflags[4:0] is STICKY: the 5 flags of every committed FP op are OR-ed in at
// Writeback. FRM[2:0] is the dynamic rounding mode used by instructions that
// have rm=111. Software access is through csrrw/csrrs/csrrc(i) executed in the
// Execute stage; the hazard unit stalls a CSR instruction in Decode while any FP
// op is still in E/M/W, so the CSR always sees fully-committed flags and FRM can
// never change under an in-flight FP op.
// =============================================================================
module fcsr_unit(
    input  wire        clk, rst_n,
    input  wire        CSRE,                // instruction in E is a CSR op
    input  wire [2:0]  Funct3E,             // 001/010/011 = rw/rs/rc, 101/110/111 = rwi/rsi/rci
    input  wire [11:0] CSRAddrE,
    input  wire [31:0] CSRSrcE,             // rs1 value (or zero-extended uimm)
    input  wire        Rs1NonZeroE,          // rs1 field != 0 (rs/rc with x0/uimm=0 do not write)
    input  wire [4:0]  FFlagsW,
    output wire [2:0]  FRM,
    output reg  [31:0] CSRReadData
);
    reg [4:0] fflags;
    reg [2:0] frm_r;
    assign FRM = frm_r;

    wire sel_fflags = (CSRAddrE == 12'h001);
    wire sel_frm    = (CSRAddrE == 12'h002);
    wire sel_fcsr   = (CSRAddrE == 12'h003);

    always @(*) begin
        CSRReadData = 32'b0;
        if (sel_fflags) CSRReadData = {27'b0, fflags};
        if (sel_frm)    CSRReadData = {29'b0, frm_r};
        if (sel_fcsr)   CSRReadData = {24'b0, frm_r, fflags};
    end

    wire do_write = CSRE && ((Funct3E[1:0] == 2'b01) || Rs1NonZeroE);
    reg [31:0] newval;
    always @(*) begin
        case (Funct3E[1:0])
            2'b01:   newval = CSRSrcE;
            2'b10:   newval = CSRReadData | CSRSrcE;
            2'b11:   newval = CSRReadData & ~CSRSrcE;
            default: newval = CSRReadData;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            fflags <= 5'b0;
            frm_r  <= 3'b0;
        end else begin
            if (do_write && sel_fflags) fflags <= newval[4:0]   | FFlagsW;
            else if (do_write && sel_fcsr) fflags <= newval[4:0] | FFlagsW;
            else fflags <= fflags | FFlagsW;
            if (do_write && sel_frm)  frm_r <= newval[2:0];
            if (do_write && sel_fcsr) frm_r <= newval[7:5];
        end
    end
endmodule
