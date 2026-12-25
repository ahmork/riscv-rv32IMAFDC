`include "fp_defs.vh"
// Top-level FPU: decode, dispatch to the arithmetic units, and result mux.
//
// valid/funct7/funct3/rs2_field describe the instruction in Execute. fcsr_frm is the
// dynamic rounding mode (used when rm = 111). busy covers the launch cycle and all
// iterations of FDIV/FSQRT. fflags_out is non-zero only in the cycle the result is valid.
module fpu_top (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [6:0]  funct7,
    input  wire [4:0]  rs2_field,
    input  wire [2:0]  funct3,
    input  wire [2:0]  fcsr_frm,
    input  wire        valid,
    input  wire        is_fma_op,
    input  wire [1:0]  fma_variant,   // 00=FMADD 01=FMSUB 10=FNMSUB 11=FNMADD (= opcode[3:2])

    input  wire [63:0] op_a, op_b, op_c,
    input  wire [31:0] int_op_a,

    output reg  [63:0] fp_result,
    output reg  [31:0] int_result,
    output reg         writes_int_rf,
    output wire        busy,
    output reg         result_valid,
    output reg  [4:0]  fflags_out
);
    wire [2:0] rm  = (funct3 == 3'b111) ? fcsr_frm : funct3;
    wire       fmt = funct7[0];

    wire op_add      = valid && !is_fma_op && (funct7[6:1] == 6'b000000);
    wire op_sub      = valid && !is_fma_op && (funct7[6:1] == 6'b000010);
    wire op_mul      = valid && !is_fma_op && (funct7[6:1] == 6'b000100);
    wire op_div      = valid && !is_fma_op && (funct7[6:1] == 6'b000110);
    wire op_sqrt     = valid && !is_fma_op && (funct7[6:1] == 6'b010110);
    wire op_sgnj     = valid && !is_fma_op && (funct7[6:1] == 6'b001000);
    wire op_minmax   = valid && !is_fma_op && (funct7[6:1] == 6'b001010);
    wire op_cvt_f2i  = valid && !is_fma_op && (funct7[6:1] == 6'b110000);
    wire op_cvt_i2f  = valid && !is_fma_op && (funct7[6:1] == 6'b110100);
    wire op_cvt_f2f  = valid && !is_fma_op && (funct7[6:1] == 6'b010000);
    wire op_cmp      = valid && !is_fma_op && (funct7[6:1] == 6'b101000);
    wire op_classify = valid && !is_fma_op && (funct7[6:1] == 6'b111000) && (funct3 == 3'b001);
    wire op_mv_xw    = valid && !is_fma_op && (funct7 == 7'b1110000)     && (funct3 == 3'b000);
    wire op_mv_wx    = valid && !is_fma_op && (funct7 == 7'b1111000);

    wire [63:0] addsub_res, mul_res, minmax_res, cvt_i2f_res, cvt_f2f_res, sgnj_res, cmp_int_res, classify_res_w, mv_wx_res, fma_res;
    wire [4:0]  addsub_flags, mul_flags, minmax_flags, cvt_i2f_flags, cvt_f2f_flags, cmp_flags, cvt_f2i_flags, fma_flags;
    wire [31:0] cvt_f2i_res, mv_xw_res;

    fp_addsub  u_addsub (.a_raw(op_a), .b_raw(op_b), .is_sub(op_sub), .rm(rm), .fmt(fmt),
                          .result(addsub_res), .flags(addsub_flags));
    fp_mul     u_mul    (.a_raw(op_a), .b_raw(op_b), .rm(rm), .fmt(fmt),
                          .result(mul_res), .flags(mul_flags));
    fp_fma     u_fma    (.a_raw(op_a), .b_raw(op_b), .c_raw(op_c), .variant(fma_variant),
                          .rm(rm), .fmt(fmt), .result(fma_res), .flags(fma_flags));
    fp_sgnj    u_sgnj   (.a_raw(op_a), .b_raw(op_b), .fmt(fmt), .variant(funct3[1:0]), .result(sgnj_res));
    fp_minmax  u_minmax (.a_raw(op_a), .b_raw(op_b), .fmt(fmt), .is_max(funct3[0]),
                          .result(minmax_res), .flags(minmax_flags));
    fp_cvt_i2f u_cvt_i2f(.a(int_op_a), .is_unsigned(rs2_field[0]), .rm(rm), .fmt(fmt),
                          .result(cvt_i2f_res), .flags(cvt_i2f_flags));
    fp_cvt_f2i u_cvt_f2i(.a_raw(op_a), .is_unsigned(rs2_field[0]), .rm(rm), .fmt(fmt),
                          .result(cvt_f2i_res), .flags(cvt_f2i_flags));
    // FCVT.S.D / FCVT.D.S: funct7[0] = DESTINATION format, rs2_field[0] = SOURCE format
    fp_cvt_f2f u_cvt_f2f(.a_raw(op_a), .src_fmt(rs2_field[0]), .dst_fmt(fmt), .rm(rm),
                          .result(cvt_f2f_res), .flags(cvt_f2f_flags));
    fp_compare u_cmp    (.a_raw(op_a), .b_raw(op_b), .fmt(fmt), .op(funct3[1:0]),
                          .int_result(cmp_int_res), .flags(cmp_flags));
    fp_classify u_class (.a_raw(op_a), .fmt(fmt), .int_result(classify_res_w));
    fp_mv_x_w  u_mvxw   (.a_raw(op_a), .result(mv_xw_res));
    fp_mv_w_x  u_mvwx   (.a(int_op_a), .result(mv_wx_res));

    // ---- multi-cycle units ----
    wire div_busy, sqrt_busy, div_done, sqrt_done;
    wire [63:0] div_res, sqrt_res;
    wire [4:0]  div_flags, sqrt_flags;

    wire div_start  = op_div  && !div_busy  && !div_done;
    wire sqrt_start = op_sqrt && !sqrt_busy && !sqrt_done;

    fp_div  u_div  (.clk(clk), .rst_n(rst_n), .start(div_start),  .a_raw(op_a), .b_raw(op_b),
                     .rm(rm), .fmt(fmt), .busy(div_busy),  .done(div_done),  .result(div_res),  .flags(div_flags));
    fp_sqrt u_sqrt (.clk(clk), .rst_n(rst_n), .start(sqrt_start), .a_raw(op_a),
                     .rm(rm), .fmt(fmt), .busy(sqrt_busy), .done(sqrt_done), .result(sqrt_res), .flags(sqrt_flags));

    // busy from the very first cycle the op is in Execute until `done`
    assign busy = (op_div && !div_done) || (op_sqrt && !sqrt_done);

    always @(*) begin
        writes_int_rf = op_cvt_f2i || op_cmp || op_classify || op_mv_xw;
        result_valid  = valid && !busy;
        int_result    = 32'b0;
        fp_result     = 64'b0;
        fflags_out    = 5'b0;

        if (is_fma_op) begin
            fp_result = fma_res; fflags_out = fma_flags;
        end
        else if (op_add || op_sub) begin fp_result = addsub_res; fflags_out = addsub_flags; end
        else if (op_mul)           begin fp_result = mul_res;    fflags_out = mul_flags;    end
        else if (op_div)           begin fp_result = div_res;    fflags_out = div_flags;  end
        else if (op_sqrt)          begin fp_result = sqrt_res;   fflags_out = sqrt_flags; end
        else if (op_sgnj)          begin fp_result = sgnj_res; end
        else if (op_minmax)        begin fp_result = minmax_res; fflags_out = minmax_flags; end
        else if (op_cvt_i2f)       begin fp_result = cvt_i2f_res; fflags_out = cvt_i2f_flags; end
        else if (op_cvt_f2f)       begin fp_result = cvt_f2f_res; fflags_out = cvt_f2f_flags; end
        else if (op_mv_wx)         begin fp_result = mv_wx_res; end
        else if (op_cvt_f2i)       begin int_result = cvt_f2i_res; fflags_out = cvt_f2i_flags; end
        else if (op_cmp)           begin int_result = cmp_int_res[31:0]; fflags_out = cmp_flags; end
        else if (op_classify)      begin int_result = classify_res_w[31:0]; end
        else if (op_mv_xw)         begin int_result = mv_xw_res; end

        if (!result_valid) fflags_out = 5'b0;
        if (is_fma_op || op_add || op_sub || op_mul || op_sgnj || op_minmax || op_cvt_i2f || op_cvt_f2f || op_cvt_f2i || op_cmp || op_classify || op_mv_xw || op_mv_wx)
            result_valid = valid;
        if (op_div)  result_valid = div_done;
        if (op_sqrt) result_valid = sqrt_done;
    end
endmodule
