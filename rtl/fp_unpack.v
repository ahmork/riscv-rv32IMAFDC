`include "fp_defs.vh"
// Raw 64-bit register bits -> flat 71-bit unpacked float (layout in fp_defs.vh).
// Steps: NaN-box check for single precision, slice fields, classify, re-bias the
// exponent, insert the implicit bit. Subnormal inputs are normalised (mantissa shifted
// left until bit 52 is set, exponent lowered to match) and zero gets a very negative
// exponent (-4000), so downstream units can assume mant[52] == 1 unless the value is zero.
module fp_unpack (
    input  wire [63:0] raw,
    input  wire        fmt,          // `FMT_S or `FMT_D
    output reg  [`UFP_W-1:0] out
);
    reg        nan_boxed_ok;
    reg [10:0] raw_exp;
    reg [51:0] raw_frac;
    reg        raw_sign;
    reg        is_zero, is_inf, is_nan, is_snan;
    reg signed [`IEXP_W-1:0] exp_r;
    reg [`IMANT_W-1:0]       mant_r;
    integer bias;
    integer lz;
    integer i;
    reg [52:0] fr53;

    always @(*) begin
        bias = (fmt == `FMT_S) ? `S_BIAS : `D_BIAS;
        nan_boxed_ok = (raw[63:32] == 32'hFFFFFFFF);

        if (fmt == `FMT_S) begin
            if (!nan_boxed_ok) begin               // improperly boxed -> canonical qNaN
                raw_sign = 1'b0;
                raw_exp  = 11'h0FF;
                raw_frac = 52'h8000000000000;
            end else begin
                raw_sign = raw[31];
                raw_exp  = {3'b000, raw[30:23]};
                raw_frac = {raw[22:0], 29'b0};
            end
        end else begin
            raw_sign = raw[63];
            raw_exp  = raw[62:52];
            raw_frac = raw[51:0];
        end

        is_zero = (raw_exp == 11'd0) && (raw_frac == 52'd0);
        if (fmt == `FMT_S) begin
            is_inf = (raw_exp[7:0] == 8'hFF) && (raw_frac == 52'd0);
            is_nan = (raw_exp[7:0] == 8'hFF) && (raw_frac != 52'd0);
        end else begin
            is_inf = (raw_exp == 11'h7FF) && (raw_frac == 52'd0);
            is_nan = (raw_exp == 11'h7FF) && (raw_frac != 52'd0);
        end
        is_snan = is_nan && (raw_frac[51] == 1'b0);

        // leading-zero count of the 53-bit {0,frac} (used for subnormals)
        fr53 = {1'b0, raw_frac};
        lz = 53;
        for (i = 52; i >= 0; i = i - 1)
            if (fr53[i] && (lz == 53)) lz = 52 - i;

        if (is_zero) begin
            exp_r  = -13'sd4000;
            mant_r = 53'd0;
        end else if (raw_exp == 11'd0) begin           // subnormal -> normalise
            exp_r  = (1 - bias) - lz;
            mant_r = {1'b0, raw_frac} << lz;
        end else begin
            exp_r  = $signed({2'b00, raw_exp}) - bias;
            mant_r = {1'b1, raw_frac};
        end

        out = `UFP_PACK(raw_sign, exp_r, mant_r, is_zero, is_inf, is_nan, is_snan);
    end
endmodule
