`include "fp_defs.vh"
// FDIV.S/D: multi-cycle radix-2 restoring divider.
// A pre-step computes the integer quotient bit, then 55 fractional bits follow with
// remainder < divisor guaranteed. Special-case flags (NaN/inf/zero/invalid/divide-by-zero)
// are latched at start so the result stays correct while the pipeline is stalled.
// Handshake: start (1 cycle) -> busy ... -> done (1 cycle, result valid).
module fp_div (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [63:0] a_raw, b_raw,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output reg         busy,
    output reg         done,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    localparam S_IDLE = 2'd0, S_DIV = 2'd1, S_FIN = 2'd2;
    localparam NFRAC = 55;

    reg [1:0] state;
    wire [`UFP_W-1:0] a, b;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));
    fp_unpack u_b (.raw(b_raw), .fmt(fmt), .out(b));

    reg [5:0]  count;
    reg [53:0] remainder;       // < divisor <= 2^53
    reg [52:0] divisor_r;
    reg [55:0] quotient;        // {int bit, 55 fraction bits}
    reg        result_sign;
    reg signed [`IEXP_W-1:0] result_exp;
    reg        l_nan, l_inf, l_zero, l_invalid, l_dz;

    wire s_nan  = a[1] | b[1] | (a[3] & b[3]) | (a[2] & b[2]);
    wire s_inv  = a[0] | b[0] | (a[3] & b[3]) | (a[2] & b[2]);
    wire s_dz   = !a[1] && !b[1] && b[3] && !a[3] && !a[2];
    wire s_inf  = !s_nan && (a[2] | b[3]);
    wire s_zero = !s_nan && !s_inf && (a[3] | b[2]);

    wire ge0 = (a[56:4] >= b[56:4]);
    reg  [54:0] shifted;
    reg  [54:0] trial;

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= S_IDLE; busy <= 1'b0; done <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
            S_IDLE: if (start) begin
                l_nan <= s_nan; l_inf <= s_inf; l_zero <= s_zero; l_invalid <= s_inv; l_dz <= s_dz;
                result_sign <= a[70] ^ b[70];
                busy <= 1'b1;
                if (s_nan | s_inf | s_zero) begin
                    state <= S_FIN;
                end else begin
                    divisor_r  <= b[56:4];
                    remainder  <= ge0 ? ({1'b0, a[56:4]} - {1'b0, b[56:4]}) : {1'b0, a[56:4]};
                    quotient   <= {55'b0, ge0};
                    result_exp <= a[69:57] - b[69:57];
                    count      <= 6'd0;
                    state      <= S_DIV;
                end
            end
            S_DIV: begin
                shifted = {remainder, 1'b0};
                trial   = shifted - {2'b0, divisor_r};
                if (!trial[54]) begin
                    remainder <= trial[53:0];
                    quotient  <= {quotient[54:0], 1'b1};
                end else begin
                    remainder <= shifted[53:0];
                    quotient  <= {quotient[54:0], 1'b0};
                end
                count <= count + 6'd1;
                if (count == NFRAC-1) state <= S_FIN;
            end
            S_FIN: begin
                busy <= 1'b0; done <= 1'b1; state <= S_IDLE;
            end
            default: state <= S_IDLE;
            endcase
        end
    end

    reg [52:0] cand_mant; reg cand_guard, cand_sticky;
    reg signed [`IEXP_W-1:0] norm_exp;
    always @(*) begin
        if (quotient[55]) begin
            cand_mant = quotient[55:3]; cand_guard = quotient[2];
            cand_sticky = (|quotient[1:0]) | (|remainder);
            norm_exp = result_exp;
        end else begin
            cand_mant = quotient[54:2]; cand_guard = quotient[1];
            cand_sticky = quotient[0] | (|remainder);
            norm_exp = result_exp - 1;
        end
    end

    fp_pack_round rounder (
        .sign(result_sign), .exp(norm_exp), .mant53(cand_mant),
        .guard53(cand_guard), .sticky53(cand_sticky), .rm(rm), .fmt(fmt),
        .force_zero(l_zero), .force_inf(l_inf | l_dz), .force_nan(l_nan),
        .in_flags({l_invalid, l_dz, 3'b0}), .result(result), .out_flags(flags));
endmodule
