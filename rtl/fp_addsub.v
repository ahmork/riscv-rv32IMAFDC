`include "fp_defs.vh"
// FADD.S/D and FSUB.S/D, built on the shared fp_addcore (exponent/magnitude
// ordering, three guard/round/sticky bits, leading-one normalisation).
module fp_addsub (
    input  wire [63:0] a_raw, b_raw,
    input  wire        is_sub,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    wire [`UFP_W-1:0] a, b;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));

    wire b_sign_eff = b[70] ^ is_sub;

    reg special_nan, special_inf, special_zero, invalid, sign_special;
    always @(*) begin
        invalid = a[0] | b[0];
        special_nan = a[1] | b[1];
        special_inf = 1'b0; special_zero = 1'b0; sign_special = 1'b0;
        if (!special_nan) begin
            if (a[2] && b[2]) begin
                if (a[70] != b_sign_eff) begin special_nan = 1'b1; invalid = 1'b1; end
                else begin special_inf = 1'b1; sign_special = a[70]; end
            end else if (a[2]) begin special_inf = 1'b1; sign_special = a[70]; end
            else if (b[2])     begin special_inf = 1'b1; sign_special = b_sign_eff; end
            else if (a[3] && b[3]) begin
                special_zero = 1'b1;
                sign_special = (a[70] == b_sign_eff) ? a[70] : (rm == `RM_RDN);
            end
        end
    end

    wire                       c_sign, c_zero;
    wire signed [`IEXP_W-1:0]  c_exp;
    wire [`IMANT_W+2:0]        c_mant;

    fp_addcore #(.W(`IMANT_W)) core (
        .sa(a[70]), .sb(b_sign_eff), .ea(a[69:57]), .eb(b[69:57]),
        .ma(a[56:4]), .mb(b[56:4]),
        .rsign(c_sign), .rexp(c_exp), .rmant(c_mant), .is_zero(c_zero));

    wire exact_cancel_sign = (rm == `RM_RDN);   // x + (-x) = +0 (or -0 when rounding down)

    fp_pack_round rounder (
        .sign      (special_zero | special_inf ? sign_special :
                    c_zero ? exact_cancel_sign : c_sign),
        .exp       (c_exp),
        .mant53    (c_mant[`IMANT_W+2 -: 53]),
        .guard53   (c_mant[2]),
        .sticky53  (c_mant[1] | c_mant[0]),
        .rm(rm), .fmt(fmt),
        .force_zero(special_zero | (!special_nan & !special_inf & c_zero)),
        .force_inf (special_inf & !special_nan),
        .force_nan (special_nan),
        .in_flags  ({invalid, 4'b0}),
        .result(result), .out_flags(flags)
    );
endmodule
