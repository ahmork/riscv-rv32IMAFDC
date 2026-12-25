`include "fp_defs.vh"
// Floating-point register file f0-f31, 64 bits wide.
//  - f0 is a normal writable register (no hardwired zero).
//  - Three read ports (rs3 is used by FMA); reads see a same-cycle write.
//  - Single-precision writes are NaN-boxed (upper 32 bits forced to ones).
module fp_register_file (
    input  wire        clk,
    input  wire        rst_n,      // active low, synchronous

    input  wire [4:0]  raddr1, raddr2, raddr3,
    output wire [63:0] rdata1, rdata2, rdata3,

    input  wire        we,
    input  wire [4:0]  waddr,
    input  wire [63:0] wdata,
    input  wire        wfmt
);

    reg [63:0] regs [0:31];
    integer i;

    wire [63:0] wdata_boxed = (wfmt == `FMT_S) ? {32'hFFFFFFFF, wdata[31:0]} : wdata;

    // combinational reads with same-cycle write-through
    assign rdata1 = (we && waddr == raddr1) ? wdata_boxed : regs[raddr1];
    assign rdata2 = (we && waddr == raddr2) ? wdata_boxed : regs[raddr2];
    assign rdata3 = (we && waddr == raddr3) ? wdata_boxed : regs[raddr3];

    always @(posedge clk) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) regs[i] <= 64'b0;
        end else if (we) begin
            regs[waddr] <= wdata_boxed;   // no waddr==0 exception -- f0 is real
        end
    end

endmodule
