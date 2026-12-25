`include "fp_defs.vh"
// FP/integer conversions (RV32): FCVT.{W,WU}.{S,D}, FCVT.{S,D}.{W,WU},
// FCVT.S.D, FCVT.D.S, FMV.X.W, FMV.W.X.

// ---- int -> float ----
module fp_cvt_i2f (
    input  wire [31:0] a,
    input  wire        is_unsigned,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    wire        sign = !is_unsigned && a[31];
    wire [31:0] mag  = sign ? (~a + 1'b1) : a;

    function automatic integer lzc32;
        input [31:0] v;
        integer i;
        begin
            lzc32 = 32;
            for (i = 31; i >= 0; i = i - 1)
                if (v[i] && (lzc32 == 32)) lzc32 = 31 - i;
        end
    endfunction

    wire is_zero_val = (mag == 32'b0);
    integer lz;
    reg signed [`IEXP_W-1:0] exp_r;
    reg [`IMANT_W-1:0] cand_mant;

    always @(*) begin
        lz = lzc32(mag);
        exp_r = 31 - lz;
        cand_mant = {mag << lz, 21'b0}; // 32 bits shifted to top + 21 zero bits = 53 bits
    end

    wire [4:0] in_flags = 5'b0;

    fp_pack_round rounder (
        .sign(sign), .exp(exp_r), .mant53(cand_mant),
        .guard53(1'b0), .sticky53(1'b0),
        .rm(rm), .fmt(fmt),
        .force_zero(is_zero_val), .force_inf(1'b0), .force_nan(1'b0),
        .in_flags(in_flags), .result(result), .out_flags(flags)
    );
endmodule


// ---- float -> int ----
// FCVT.W[U].x: out-of-range or NaN inputs saturate and raise NV; an inexact
// in-range conversion raises NX.
module fp_cvt_f2i (
    input  wire [63:0] a_raw,
    input  wire        is_unsigned,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output reg  [31:0] result,
    output reg  [4:0]  flags
);
    wire [`UFP_W-1:0] a;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));

    wire        sgn = a[70];
    wire signed [`IEXP_W-1:0] ex = a[69:57];
    wire [52:0] mant = a[56:4];

    reg [63:0] m64, ipart, rnd;
    reg guard, sticky, round_up, big, ovf;
    integer drop;

    always @(*) begin
        m64 = {11'b0, mant};
        big = (ex > 40);                 // certainly out of 32-bit range
        guard = 1'b0; sticky = 1'b0; ipart = 64'b0; drop = 0; ovf = 1'b0;
        if (a[3]) begin
            ipart = 0;
        end else if (!big) begin
            if (ex >= 52) begin
                ipart = m64 << (ex - 52);
            end else begin
                drop   = 52 - ex;        // 1 .. ~1126
                ipart  = (drop >= 64) ? 64'b0 : (m64 >> drop);
                guard  = (drop >= 1 && drop <= 64) ? m64[drop-1 +: 1] : 1'b0;
                sticky = (drop >= 2) ? (|(m64 & ((64'd1 << (drop-1)) - 64'd1))) : 1'b0;
                if (drop > 64) begin guard = 1'b0; sticky = |mant; end
            end
        end
        case (rm)
            `RM_RNE: round_up = guard & (sticky | ipart[0]);
            `RM_RTZ: round_up = 1'b0;
            `RM_RDN: round_up = (guard | sticky) & sgn;
            `RM_RUP: round_up = (guard | sticky) & ~sgn;
            `RM_RMM: round_up = guard;
            default: round_up = guard & (sticky | ipart[0]);
        endcase
        rnd = ipart + (round_up ? 64'd1 : 64'd0);

        flags = 5'b0;
        if (a[1]) begin                                   // NaN
            result = is_unsigned ? 32'hFFFFFFFF : 32'h7FFFFFFF;
            flags[`FFLAG_NV] = 1'b1;
        end else if (is_unsigned) begin
            ovf = a[2] | big | (sgn ? (rnd != 0) : (rnd >= 64'h100000000));
            if (ovf) begin
                result = sgn ? 32'h0 : 32'hFFFFFFFF;
                flags[`FFLAG_NV] = 1'b1;
            end else begin
                result = rnd[31:0];
                flags[`FFLAG_NX] = guard | sticky;
            end
        end else begin
            ovf = a[2] | big | (sgn ? (rnd > 64'h80000000) : (rnd >= 64'h80000000));
            if (ovf) begin
                result = sgn ? 32'h80000000 : 32'h7FFFFFFF;
                flags[`FFLAG_NV] = 1'b1;
            end else begin
                result = sgn ? (~rnd[31:0] + 32'd1) : rnd[31:0];
                flags[`FFLAG_NX] = guard | sticky;
            end
        end
    end
endmodule


// ---- float -> float: FCVT.D.S (widen, exact) / FCVT.S.D (narrow, may round) ----
module fp_cvt_f2f (
    input  wire [63:0] a_raw,
    input  wire        src_fmt,
    input  wire        dst_fmt,
    input  wire [2:0]  rm,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    wire [`UFP_W-1:0] a;
    fp_unpack u_a (.raw(a_raw), .fmt(src_fmt), .out(a));

    wire [4:0] in_flags = {`UFP_ISSNAN(a), 4'b0};

    fp_pack_round rounder (
        .sign(`UFP_SIGN(a)), .exp(`UFP_EXP(a)), .mant53(`UFP_MANT(a)),
        .guard53(1'b0), .sticky53(1'b0),
        .rm(rm), .fmt(dst_fmt),
        .force_zero(`UFP_ISZERO(a)), .force_inf(`UFP_ISINF(a)), .force_nan(`UFP_ISNAN(a)),
        .in_flags(in_flags), .result(result), .out_flags(flags)
    );
endmodule


// ---- FMV.X.W / FMV.W.X: pure wiring, zero arithmetic ----
module fp_mv_x_w (input wire [63:0] a_raw, output wire [31:0] result);
    assign result = a_raw[31:0];
endmodule

module fp_mv_w_x (input wire [31:0] a, output wire [63:0] result);
    assign result = {32'hFFFFFFFF, a};
endmodule
