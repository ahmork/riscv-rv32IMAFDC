`include "fp_defs.vh"
// Shared final rounding and packing stage.
// Input : sign, unbiased exponent, a normalised 53-bit mantissa (bit 52 = 1),
//         one guard bit and one sticky bit below it.
// Output: NaN-boxed (single) / plain (double) 64-bit result and fflags.
// Single-precision rounding is applied at bit 29 of the 53-bit mantissa. Subnormal
// results are denormalised and rounded, overflow follows the rounding mode, and the
// underflow flag is raised when the result is tiny after rounding and inexact.
module fp_pack_round (
    input  wire         sign,
    input  wire signed [`IEXP_W-1:0] exp,
    input  wire [`IMANT_W-1:0]       mant53,
    input  wire         guard53,
    input  wire         sticky53,
    input  wire [2:0]   rm,
    input  wire         fmt,
    input  wire         force_zero,
    input  wire         force_inf,
    input  wire         force_nan,
    input  wire [4:0]   in_flags,
    output reg  [63:0]  result,
    output reg  [4:0]   out_flags
);
    integer bias, emin, emax;
    reg denorm;
    integer sh;
    reg [54:0] E, Eshift;
    reg [54:0] smask;
    reg [52:0] kept;
    reg g, s, lsb, round_up, inexact;
    reg [53:0] sum54;
    reg carry;
    reg [52:0] mant_r;
    integer e_used, e_r;
    reg implicit;
    reg [10:0] biased;
    reg [51:0] frac;
    reg overflow, tiny;
    // unbounded-exponent rounding check (for UF "after rounding" rule)
    reg g_u, s_u, lsb_u, up_u, unb_carry;

    always @(*) begin
        bias = (fmt == `FMT_S) ? `S_BIAS : `D_BIAS;
        emin = 1 - bias;
        emax = bias;
        E    = {mant53, guard53, sticky53};

        denorm = ($signed(exp) < emin);
        sh     = denorm ? (emin - $signed(exp)) : 0;
        smask  = ~({55{1'b1}} << sh);
        if (sh >= 55) begin
            Eshift = {54'b0, |E};
        end else begin
            Eshift = (E >> sh) | {54'b0, |(E & smask)};
        end
        e_used = denorm ? emin : $signed(exp);

        if (fmt == `FMT_D) begin
            kept = Eshift[54:2]; g = Eshift[1]; s = Eshift[0];
            lsb  = kept[0];
        end else begin
            kept = {Eshift[54:31], 29'b0}; g = Eshift[30]; s = |Eshift[29:0];
            lsb  = kept[29];
        end

        case (rm)
            `RM_RNE: round_up = g & (s | lsb);
            `RM_RTZ: round_up = 1'b0;
            `RM_RDN: round_up = (g | s) & sign;
            `RM_RUP: round_up = (g | s) & ~sign;
            `RM_RMM: round_up = g;
            default: round_up = g & (s | lsb);
        endcase
        inexact = g | s;

        sum54  = {1'b0, kept} + (round_up ? ((fmt == `FMT_D) ? 54'd1 : 54'd536870912) : 54'd0);
        carry  = sum54[53];
        mant_r = carry ? sum54[53:1] : sum54[52:0];
        e_r    = carry ? (e_used + 1) : e_used;
        implicit = mant_r[52];

        // "tiny after rounding": only a value in [minnormal/2, minnormal) can
        // round (with unbounded exponent range) up to exactly minnormal.
        if (fmt == `FMT_D) begin g_u = guard53; s_u = sticky53; lsb_u = mant53[0]; end
        else begin g_u = mant53[28]; s_u = (|mant53[27:0]) | guard53 | sticky53; lsb_u = mant53[29]; end
        case (rm)
            `RM_RNE: up_u = g_u & (s_u | lsb_u);
            `RM_RTZ: up_u = 1'b0;
            `RM_RDN: up_u = (g_u | s_u) & sign;
            `RM_RUP: up_u = (g_u | s_u) & ~sign;
            `RM_RMM: up_u = g_u;
            default: up_u = g_u & (s_u | lsb_u);
        endcase
        unb_carry = up_u & ((fmt == `FMT_D) ? (&mant53) : (&mant53[52:29]));
        tiny = denorm && !(sh == 1 && unb_carry);

        overflow = implicit && (e_r > emax);

        biased = implicit ? (e_r + bias) : 11'd0;
        frac   = mant_r[51:0];

        out_flags = in_flags;
        if (force_nan) begin
            result = (fmt == `FMT_S) ? {32'hFFFFFFFF, 32'h7FC00000} : 64'h7FF8000000000000;
        end else if (force_zero) begin
            result = (fmt == `FMT_S) ? {32'hFFFFFFFF, sign, 31'b0} : {sign, 63'b0};
        end else if (force_inf) begin
            result = (fmt == `FMT_S) ? {32'hFFFFFFFF, sign, 8'hFF, 23'b0} : {sign, 11'h7FF, 52'b0};
        end else if (overflow) begin
            out_flags[`FFLAG_OF] = 1'b1;
            out_flags[`FFLAG_NX] = 1'b1;
            if (rm == `RM_RTZ || (rm == `RM_RDN && !sign) || (rm == `RM_RUP && sign))
                result = (fmt == `FMT_S) ? {32'hFFFFFFFF, sign, 8'hFE, 23'h7FFFFF}
                                         : {sign, 11'h7FE, 52'hFFFFFFFFFFFFF};
            else
                result = (fmt == `FMT_S) ? {32'hFFFFFFFF, sign, 8'hFF, 23'b0}
                                         : {sign, 11'h7FF, 52'b0};
        end else begin
            out_flags[`FFLAG_NX] = out_flags[`FFLAG_NX] | inexact;
            out_flags[`FFLAG_UF] = out_flags[`FFLAG_UF] | (inexact & tiny);
            if (fmt == `FMT_S) result = {32'hFFFFFFFF, sign, biased[7:0], frac[51:29]};
            else               result = {sign, biased[10:0], frac};
        end
    end
endmodule
