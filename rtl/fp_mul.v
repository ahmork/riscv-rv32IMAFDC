`include "fp_defs.vh"
// FMUL.S/D: exponents add, mantissas multiply. Two 53-bit mantissas in [1,2) give an
// exact 106-bit product in [1,4); if it is >= 2 it is shifted right once and the
// exponent incremented.
module fp_mul (
    input  wire [63:0] a_raw, b_raw,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output wire [63:0] result,
    output wire [4:0]  flags
);

    wire [`UFP_W-1:0] a, b;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));

    wire result_sign = `UFP_SIGN(a) ^ `UFP_SIGN(b);

    reg special_nan, special_inf, special_zero, invalid;
    always @(*) begin
        invalid = `UFP_ISSNAN(a) | `UFP_ISSNAN(b);
        special_nan = `UFP_ISNAN(a) | `UFP_ISNAN(b);
        special_inf = 1'b0;
        special_zero = 1'b0;
        if (!special_nan) begin
            if ((`UFP_ISINF(a) && `UFP_ISZERO(b)) || (`UFP_ISZERO(a) && `UFP_ISINF(b))) begin
                special_nan = 1'b1;
                invalid = 1'b1;
            end else if (`UFP_ISINF(a) || `UFP_ISINF(b)) begin
                special_inf = 1'b1;
            end else if (`UFP_ISZERO(a) || `UFP_ISZERO(b)) begin
                special_zero = 1'b1;
            end
        end
    end

    wire [2*`IMANT_W-1:0] product = `UFP_MANT(a) * `UFP_MANT(b);
    wire signed [`IEXP_W-1:0] exp_sum = `UFP_EXP(a) + `UFP_EXP(b);
    wire top_bit_set = product[2*`IMANT_W-1];

    reg [`IMANT_W-1:0] cand_mant;
    reg cand_guard, cand_sticky;
    reg signed [`IEXP_W-1:0] norm_exp;

    always @(*) begin
        if (top_bit_set) begin
            cand_mant   = product[2*`IMANT_W-1 -: `IMANT_W];
            cand_guard  = product[2*`IMANT_W-1-`IMANT_W];
            cand_sticky = |product[2*`IMANT_W-1-`IMANT_W-1:0];
            norm_exp    = exp_sum + 1;
        end else begin
            cand_mant   = product[2*`IMANT_W-2 -: `IMANT_W];
            cand_guard  = product[2*`IMANT_W-2-`IMANT_W];
            cand_sticky = |product[2*`IMANT_W-2-`IMANT_W-1:0];
            norm_exp    = exp_sum;
        end
    end

    wire [4:0] in_flags = {invalid, 4'b0};

    fp_pack_round rounder (
        .sign(result_sign), .exp(norm_exp), .mant53(cand_mant),
        .guard53(cand_guard), .sticky53(cand_sticky),
        .rm(rm), .fmt(fmt),
        .force_zero(special_zero), .force_inf(special_inf), .force_nan(special_nan),
        .in_flags(in_flags), .result(result), .out_flags(flags)
    );

endmodule
