`include "fp_defs.vh"
// FMADD / FMSUB / FNMSUB / FNMADD with a single rounding (truly fused).
// The full 106-bit product is added to the addend in the wide fp_addcore (W=106)
// and rounded once.
//   variant: 00 FMADD (a*b + c)     01 FMSUB (a*b - c)
//            10 FNMSUB (-(a*b) + c) 11 FNMADD (-(a*b) - c)
module fp_fma (
    input  wire [63:0] a_raw, b_raw, c_raw,
    input  wire [1:0]  variant,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    wire [`UFP_W-1:0] a, b, c;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));
    fp_unpack u_c (.raw(c_raw), .fmt(fmt), .out(c));

    wire neg_prod = variant[1];
    wire sub_c    = variant[0];
    wire p_sign   = a[70] ^ b[70] ^ neg_prod;
    wire c_sign_e = c[70] ^ sub_c;

    wire prod_zero = a[3] | b[3];
    wire prod_inf  = a[2] | b[2];

    reg special_nan, special_inf, special_zero, invalid, sign_special;
    always @(*) begin
        invalid = a[0] | b[0] | c[0];
        special_nan = a[1] | b[1] | c[1];
        special_inf = 1'b0; special_zero = 1'b0; sign_special = 1'b0;
        if ((a[2] && b[3]) || (a[3] && b[2])) begin   // inf * 0 : invalid, even if c is a quiet NaN
            special_nan = 1'b1; invalid = 1'b1;
        end else if (!special_nan) begin
            if (prod_inf && c[2]) begin
                if (p_sign != c_sign_e) begin special_nan = 1'b1; invalid = 1'b1; end
                else begin special_inf = 1'b1; sign_special = p_sign; end
            end else if (prod_inf) begin special_inf = 1'b1; sign_special = p_sign; end
            else if (c[2])        begin special_inf = 1'b1; sign_special = c_sign_e; end
            else if (prod_zero && c[3]) begin
                special_zero = 1'b1;
                sign_special = (p_sign == c_sign_e) ? p_sign : (rm == `RM_RDN);
            end
        end
    end

    // exact 106-bit product, normalised so the leading one sits at bit 105
    wire [105:0] prod = a[56:4] * b[56:4];
    wire         top  = prod[105];
    wire [105:0] prod_n = top ? prod : (prod << 1);
    wire signed [`IEXP_W-1:0] p_exp = prod_zero ? -13'sd4000
                                    : (a[69:57] + b[69:57] + (top ? 13'sd1 : 13'sd0));

    wire                       r_sign, r_zero;
    wire signed [`IEXP_W-1:0]  r_exp;
    wire [108:0]               r_mant;

    fp_addcore #(.W(106)) core (
        .sa(p_sign), .sb(c_sign_e), .ea(p_exp), .eb(c[69:57]),
        .ma(prod_n), .mb({c[56:4], 53'b0}),
        .rsign(r_sign), .rexp(r_exp), .rmant(r_mant), .is_zero(r_zero));

    fp_pack_round rounder (
        .sign      (special_zero | special_inf ? sign_special :
                    r_zero ? (rm == `RM_RDN) : r_sign),
        .exp       (r_exp),
        .mant53    (r_mant[108 -: 53]),
        .guard53   (r_mant[55]),
        .sticky53  (|r_mant[54:0]),
        .rm(rm), .fmt(fmt),
        .force_zero(special_zero | (!special_nan & !special_inf & r_zero)),
        .force_inf (special_inf & !special_nan),
        .force_nan (special_nan),
        .in_flags  ({invalid, 4'b0}),
        .result(result), .out_flags(flags)
    );
endmodule
