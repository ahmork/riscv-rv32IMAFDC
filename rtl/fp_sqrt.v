`include "fp_defs.vh"
// FSQRT.S/D: multi-cycle digit-recurrence square root.
// radicand = adjusted mantissa (54 bits) << 56 (110 bits); 55 iterations of 2 bits give a
// 55-bit root. Special-case flags are latched at start.
module fp_sqrt (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [63:0] a_raw,
    input  wire [2:0]  rm,
    input  wire        fmt,
    output reg         busy,
    output reg         done,
    output wire [63:0] result,
    output wire [4:0]  flags
);
    localparam S_IDLE = 2'd0, S_IT = 2'd1, S_FIN = 2'd2;
    localparam ITERS = 55;

    reg [1:0] state;
    wire [`UFP_W-1:0] a;
    fp_unpack u_a (.raw(a_raw), .fmt(fmt), .out(a));

    reg [5:0]   count;
    reg [109:0] radicand;
    reg [56:0]  remainder;
    reg [54:0]  root;
    reg         result_sign;
    reg signed [`IEXP_W-1:0] result_exp;
    reg         l_nan, l_inf, l_zero, l_invalid;

    wire s_inv  = a[0] | (a[70] & !a[3] & !a[1]);
    wire s_nan  = a[1] | s_inv;
    wire s_inf  = !s_nan && a[2];
    wire s_zero = !s_nan && a[3];

    wire signed [`IEXP_W-1:0] e_a = a[69:57];
    wire exp_odd = e_a[0];
    wire [53:0] adj_mant = exp_odd ? {a[56:4], 1'b0} : {1'b0, a[56:4]};

    reg [56:0] shifted_rem, trial;

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= S_IDLE; busy <= 1'b0; done <= 1'b0;
        end else begin
            done <= 1'b0;
            case (state)
            S_IDLE: if (start) begin
                l_nan <= s_nan; l_inf <= s_inf; l_zero <= s_zero; l_invalid <= s_inv;
                result_sign <= a[70];
                busy <= 1'b1;
                if (s_nan | s_inf | s_zero) state <= S_FIN;
                else begin
                    radicand   <= {adj_mant, 56'b0};
                    remainder  <= 0;
                    root       <= 0;
                    count      <= 0;
                    result_exp <= (e_a - (exp_odd ? 13'sd1 : 13'sd0)) >>> 1;
                    state      <= S_IT;
                end
            end
            S_IT: begin
                shifted_rem = {remainder[54:0], radicand[109:108]};
                trial       = {root, 2'b01};
                if (shifted_rem >= trial) begin
                    remainder <= shifted_rem - trial;
                    root      <= {root[53:0], 1'b1};
                end else begin
                    remainder <= shifted_rem;
                    root      <= {root[53:0], 1'b0};
                end
                radicand <= radicand << 2;
                count    <= count + 6'd1;
                if (count == ITERS-1) state <= S_FIN;
            end
            S_FIN: begin busy <= 1'b0; done <= 1'b1; state <= S_IDLE; end
            default: state <= S_IDLE;
            endcase
        end
    end

    fp_pack_round rounder (
        .sign(result_sign), .exp(result_exp), .mant53(root[54:2]),
        .guard53(root[1]), .sticky53(root[0] | (|remainder)), .rm(rm), .fmt(fmt),
        .force_zero(l_zero), .force_inf(l_inf), .force_nan(l_nan),
        .in_flags({l_invalid, 4'b0}), .result(result), .out_flags(flags));
endmodule
