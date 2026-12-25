`include "fp_defs.vh"
// Wide magnitude add/subtract core shared by FADD/FSUB (W=53) and the fused
// multiply-add (W=106).
//
// Both operands are (sign, exponent, mantissa) with the mantissa leading one at
// bit W-1 (or a zero mantissa with a very negative exponent). Three extra low
// bits (guard/round/sticky) are kept while aligning.
// Output: normalised (W+3)-bit mantissa with its leading one at bit W+2, plus the
// matching exponent. is_zero flags an exact-zero sum.
module fp_addcore #(parameter W = 53) (
    input  wire                         sa, sb,
    input  wire signed [`IEXP_W-1:0]    ea, eb,
    input  wire [W-1:0]                 ma, mb,
    output reg                          rsign,
    output reg  signed [`IEXP_W-1:0]    rexp,
    output reg  [W+2:0]                 rmant,
    output reg                          is_zero
);
    localparam X = W + 3;                       // extended width
    reg a_ge_b;
    reg                         bsign, ssign;
    reg signed [`IEXP_W-1:0]    bexp, sexp;
    reg [X-1:0]                 bigx, smallx, shifted;
    integer d;
    reg [X:0] sum;
    integer p, i;
    reg [X-1:0] mask;

    always @(*) begin
        a_ge_b = (ea > eb) || ((ea == eb) && (ma >= mb));
        bsign = a_ge_b ? sa : sb;   ssign = a_ge_b ? sb : sa;
        bexp  = a_ge_b ? ea : eb;   sexp  = a_ge_b ? eb : ea;
        bigx   = {(a_ge_b ? ma : mb), 3'b000};
        smallx = {(a_ge_b ? mb : ma), 3'b000};
        d = bexp - sexp;

        mask = ~({X{1'b1}} << d);
        if (d >= X) begin
            shifted = {{(X-1){1'b0}}, |smallx};
        end else begin
            shifted = (smallx >> d) | {{(X-1){1'b0}}, |(smallx & mask)};
        end

        if (bsign != ssign) sum = {1'b0, bigx} - {1'b0, shifted};
        else                sum = {1'b0, bigx} + {1'b0, shifted};

        // leading-one position
        p = -1;
        for (i = X; i >= 0; i = i - 1)
            if (sum[i] && p == -1) p = i;

        rsign   = bsign;
        is_zero = (p == -1);
        if (p == -1) begin
            rmant = {X{1'b0}};
            rexp  = 0;
        end else if (p == X) begin                     // carry out: shift right 1
            rmant = {sum[X:2], sum[1] | sum[0]};
            rexp  = bexp + 1;
        end else begin                                  // shift left (cancellation)
            rmant = sum[X-1:0] << ((X-1) - p);
            rexp  = bexp - ((X-1) - p);
        end
    end
endmodule
