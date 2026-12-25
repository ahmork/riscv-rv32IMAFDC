`include "fp_defs.vh"
// FEQ/FLT/FLE and FMIN/FMAX. Pure comparison on the unpacked fields (no rounding).
// +0 and -0 compare equal.
module fp_compare (
    input  wire [63:0] a_raw, b_raw,
    input  wire        fmt,
    input  wire [1:0]  op,        // funct3[1:0]: 00=FLE, 01=FLT, 10=FEQ (RISC-V encoding)
    output reg  [63:0] int_result,
    output reg  [4:0]  flags
);

    wire [`UFP_W-1:0] a, b;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));

    reg both_zero, mag_a_gt_b, mag_a_eq_b, eq, lt;
    always @(*) begin
        both_zero = `UFP_ISZERO(a) && `UFP_ISZERO(b);

        if (`UFP_EXP(a) != `UFP_EXP(b)) begin
            mag_a_gt_b = ($signed(`UFP_EXP(a)) > $signed(`UFP_EXP(b)));
            mag_a_eq_b = 1'b0;
        end else begin
            mag_a_gt_b = (`UFP_MANT(a) > `UFP_MANT(b));
            mag_a_eq_b = (`UFP_MANT(a) == `UFP_MANT(b));
        end

        if (both_zero) begin
            eq = 1'b1; lt = 1'b0;
        end else if (`UFP_SIGN(a) != `UFP_SIGN(b)) begin
            eq = 1'b0; lt = `UFP_SIGN(a);
        end else if (`UFP_SIGN(a)) begin
            eq = mag_a_eq_b;
            lt = mag_a_gt_b && !mag_a_eq_b;
        end else begin
            eq = mag_a_eq_b;
            lt = !mag_a_gt_b && !mag_a_eq_b;
        end
    end

    wire any_nan  = `UFP_ISNAN(a) | `UFP_ISNAN(b);
    wire any_snan = `UFP_ISSNAN(a) | `UFP_ISSNAN(b);

    always @(*) begin
        flags = 5'b0;
        if (any_nan) begin
            int_result = 64'b0;
            case (op)
                2'b10:   flags[`FFLAG_NV] = any_snan;     // FEQ: only signalling NaN
                default: flags[`FFLAG_NV] = 1'b1;         // FLT/FLE: any NaN
            endcase
        end else begin
            case (op)
                2'b10:   int_result = {63'b0, eq};
                2'b01:   int_result = {63'b0, lt};
                2'b00:   int_result = {63'b0, (lt | eq)};
                default: int_result = 64'b0;
            endcase
        end
    end

endmodule


// =============================================================================
// fp_minmax.v — FMIN.S/D, FMAX.S/D
// -0 counts as < +0 here (unlike FEQ, where they compare equal). If exactly
// one operand is a (quiet) NaN, return the other operand; if both are NaN,
// return the canonical NaN.
// =============================================================================
module fp_minmax (
    input  wire [63:0] a_raw, b_raw,
    input  wire        fmt,
    input  wire        is_max,
    output reg  [63:0] result,
    output reg  [4:0]  flags
);

    wire [`UFP_W-1:0] a, b;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));

    reg a_lt_b;
    always @(*) begin
        if (`UFP_ISZERO(a) && `UFP_ISZERO(b))
            a_lt_b = `UFP_SIGN(a) && !`UFP_SIGN(b);
        else if (`UFP_SIGN(a) != `UFP_SIGN(b))
            a_lt_b = `UFP_SIGN(a);
        else if (`UFP_EXP(a) != `UFP_EXP(b))
            a_lt_b = `UFP_SIGN(a) ? ($signed(`UFP_EXP(a)) > $signed(`UFP_EXP(b))) : ($signed(`UFP_EXP(a)) < $signed(`UFP_EXP(b)));
        else
            a_lt_b = `UFP_SIGN(a) ? (`UFP_MANT(a) > `UFP_MANT(b)) : (`UFP_MANT(a) < `UFP_MANT(b));
    end

    always @(*) begin
        flags = 5'b0;
        flags[`FFLAG_NV] = `UFP_ISSNAN(a) | `UFP_ISSNAN(b);
        if (`UFP_ISNAN(a) && `UFP_ISNAN(b))
            result = (fmt == `FMT_S) ? {32'hFFFFFFFF, 32'h7FC00000} : 64'h7FF8000000000000;
        else if (`UFP_ISNAN(a))
            result = b_raw;
        else if (`UFP_ISNAN(b))
            result = a_raw;
        else
            result = (a_lt_b ^ is_max) ? a_raw : b_raw;
    end

endmodule
