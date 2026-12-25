`include "fp_defs.vh"
// FSGNJ/FSGNJN/FSGNJX and FCLASS.
module fp_sgnj (
    input  wire [63:0] a_raw, b_raw,
    input  wire        fmt,
    input  wire [1:0]  variant,   // 00=FSGNJ, 01=FSGNJN, 10=FSGNJX
    output reg  [63:0] result
);
    wire sign_a = (fmt == `FMT_S) ? a_raw[31] : a_raw[63];
    wire sign_b = (fmt == `FMT_S) ? b_raw[31] : b_raw[63];
    reg new_sign;

    always @(*) begin
        case (variant)
            2'b00:   new_sign = sign_b;
            2'b01:   new_sign = ~sign_b;
            2'b10:   new_sign = sign_a ^ sign_b;
            default: new_sign = sign_b;
        endcase

        if (fmt == `FMT_S)
            result = {32'hFFFFFFFF, new_sign, a_raw[30:0]};
        else
            result = {new_sign, a_raw[62:0]};
    end
endmodule


// =============================================================================
// fp_classify.v — FCLASS.S/D: one-hot 10-bit classification
// bit0=-inf bit1=-normal bit2=-subnormal bit3=-0 bit4=+0 bit5=+subnormal
// bit6=+normal bit7=+inf bit8=signalling NaN bit9=quiet NaN
// =============================================================================
module fp_classify (
    input  wire [63:0] a_raw,
    input  wire        fmt,
    output reg  [63:0] int_result
);
    wire [`UFP_W-1:0] a;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));

    // Subnormal: finite, non-zero, exponent below the minimum normal exponent.
    wire signed [`IEXP_W-1:0] emin_v = (fmt == `FMT_S) ? -13'sd126 : -13'sd1022;
    wire is_subnormal = !a[3] && !a[2] && !a[1] && ($signed(a[69:57]) < emin_v);

    always @(*) begin
        int_result = 64'b0;
        if (`UFP_ISNAN(a))                                      int_result[9] = ~`UFP_ISSNAN(a);
        if (`UFP_ISSNAN(a))                                     int_result[8] = 1'b1;
        if (`UFP_ISINF(a)  &&  `UFP_SIGN(a))                    int_result[0] = 1'b1;
        if (`UFP_ISINF(a)  && !`UFP_SIGN(a))                     int_result[7] = 1'b1;
        if (`UFP_ISZERO(a) &&  `UFP_SIGN(a))                     int_result[3] = 1'b1;
        if (`UFP_ISZERO(a) && !`UFP_SIGN(a))                     int_result[4] = 1'b1;
        if (is_subnormal &&  `UFP_SIGN(a))                       int_result[2] = 1'b1;
        if (is_subnormal && !`UFP_SIGN(a))                       int_result[5] = 1'b1;
        if (!`UFP_ISZERO(a) && !`UFP_ISINF(a) && !`UFP_ISNAN(a) && !is_subnormal &&  `UFP_SIGN(a)) int_result[1] = 1'b1;
        if (!`UFP_ISZERO(a) && !`UFP_ISINF(a) && !`UFP_ISNAN(a) && !is_subnormal && !`UFP_SIGN(a)) int_result[6] = 1'b1;
    end
endmodule
