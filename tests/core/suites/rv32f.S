/* RV32F (single precision) and the fflags/frm/fcsr CSRs.
   Every FP result is followed by the fflags it raised (read and cleared with csrrw).
   Groups: fp_arith fp_sqrt_minmax fp_cmp_class fp_fma fp_cvt fp_move fp_round csr */
#include "common.inc"

    RESULTS fp_arith,       48
    RESULTS fp_sqrt_minmax, 40
    RESULTS fp_cmp_class,   64
    RESULTS fp_fma,         36
    RESULTS fp_cvt,         48
    RESULTS fp_move,        16
    RESULTS fp_round,       56
    RESULTS csr,            24

    .data
    .balign 8
f_vals:                     /* index: value */
    .word 0x40600000        /*  0:  3.5 */
    .word 0xbfa00000        /*  1: -1.25 */
    .word 0x00000000        /*  2: +0 */
    .word 0x80000000        /*  3: -0 */
    .word 0x7f800000        /*  4: +inf */
    .word 0xff800000        /*  5: -inf */
    .word 0x7fc00000        /*  6: quiet NaN */
    .word 0x7f800001        /*  7: signalling NaN */
    .word 0x00000001        /*  8: smallest subnormal */
    .word 0x3f800000        /*  9:  1.0 */
    .word 0x7f7fffff        /* 10: largest finite */
    .word 0x40490fdb        /* 11:  pi */
    .word 0x3f000000        /* 12:  0.5 */
    .word 0x40400000        /* 13:  3.0 */
    .word 0x40200000        /* 14:  2.5 */
    .word 0x501502f9        /* 15:  1e10 */
    .word 0xc0200000        /* 16: -2.5 */
    .word 0x00800000        /* 17: smallest normal */
    .word 0x80000001        /* 18: negative subnormal */
    .word 0x33c00000        /* 19: 1.5 * 2^-24 (rounding probe) */
fbuf:    .word 0, 0

    BEGIN
    la    s10, f_vals

    .macro FB op, ia, ib                /* binary: result, fflags */
    flw   ft0, \ia*4(s10)
    flw   ft1, \ib*4(s10)
    \op   ft2, ft0, ft1
    FSTS  ft2
    STFLAGS
    .endm

    .macro FC op, ia, ib                /* comparison: integer result, fflags */
    flw   ft0, \ia*4(s10)
    flw   ft1, \ib*4(s10)
    \op   t2, ft0, ft1
    ST    t2
    STFLAGS
    .endm

    .macro FU op, ia                    /* unary FP -> FP */
    flw   ft0, \ia*4(s10)
    \op   ft2, ft0
    FSTS  ft2
    STFLAGS
    .endm

    .macro FI op, ia                    /* unary FP -> integer (fclass, fcvt.w) */
    flw   ft0, \ia*4(s10)
    \op   t2, ft0
    ST    t2
    STFLAGS
    .endm

    .macro FM op, ia, ib, ic            /* fused multiply-add family */
    flw   ft0, \ia*4(s10)
    flw   ft1, \ib*4(s10)
    flw   ft2, \ic*4(s10)
    \op   ft3, ft0, ft1, ft2
    FSTS  ft3
    STFLAGS
    .endm

/* ---------------- fadd fsub fmul fdiv ---------------- */
    GROUP fp_arith
    FB fadd.s, 0, 1
    FB fadd.s, 4, 5
    FB fadd.s, 10, 10
    FB fadd.s, 7, 9
    FB fsub.s, 0, 1
    FB fsub.s, 4, 4
    FB fsub.s, 9, 8
    FB fsub.s, 6, 9
    FB fmul.s, 0, 1
    FB fmul.s, 2, 4
    FB fmul.s, 10, 10
    FB fmul.s, 8, 12
    FB fdiv.s, 0, 1
    FB fdiv.s, 9, 2
    FB fdiv.s, 2, 2
    FB fdiv.s, 9, 13
    ENDGROUP 48

/* ---------------- fsqrt fmin fmax fsgnj* ---------------- */
    GROUP fp_sqrt_minmax
    FU fsqrt.s, 0
    FU fsqrt.s, 1
    FU fsqrt.s, 3
    FU fsqrt.s, 4
    FU fsqrt.s, 7
    FU fsqrt.s, 13
    FB fmin.s, 0, 1
    FB fmin.s, 2, 3
    FB fmin.s, 6, 9
    FB fmin.s, 7, 9
    FB fmax.s, 0, 1
    FB fmax.s, 2, 3
    FB fmax.s, 6, 9
    FB fmax.s, 7, 9
    FB fmin.s, 1, 16
    FB fmax.s, 1, 16
    flw   ft0, 0*4(s10)
    flw   ft1, 1*4(s10)
    fsgnj.s  ft2, ft0, ft1
    FSTS  ft2
    fsgnjn.s ft2, ft0, ft1
    FSTS  ft2
    fsgnjx.s ft2, ft0, ft1
    FSTS  ft2
    fsgnjx.s ft2, ft1, ft1
    FSTS  ft2
    fmv.s ft2, ft1                      /* pseudo-instruction for fsgnj.s */
    FSTS  ft2
    fneg.s ft2, ft0
    FSTS  ft2
    fabs.s ft2, ft1
    FSTS  ft2
    ENDGROUP 40

/* ---------------- feq flt fle fclass ---------------- */
    GROUP fp_cmp_class
    FC feq.s, 0, 1
    FC feq.s, 2, 3
    FC feq.s, 6, 9
    FC feq.s, 7, 9
    FC feq.s, 0, 0
    FC flt.s, 0, 1
    FC flt.s, 1, 0
    FC flt.s, 9, 0                      /* two positive operands */
    FC flt.s, 0, 9
    FC fle.s, 0, 9
    FC fle.s, 9, 0
    FC flt.s, 1, 16                     /* two negative operands */
    FC flt.s, 16, 1
    FC fle.s, 1, 16
    FC fle.s, 16, 1
    FC flt.s, 2, 3
    FC flt.s, 6, 9
    FC flt.s, 7, 9
    FC fle.s, 0, 1
    FC fle.s, 1, 0
    FC fle.s, 2, 3
    FC fle.s, 6, 9
    FC fle.s, 0, 0
    FI fclass.s, 0
    FI fclass.s, 1
    FI fclass.s, 2
    FI fclass.s, 3
    FI fclass.s, 4
    FI fclass.s, 5
    FI fclass.s, 6
    FI fclass.s, 7
    ENDGROUP 64

/* ---------------- fmadd fmsub fnmsub fnmadd ---------------- */
    GROUP fp_fma
    FM fmadd.s,  0, 1, 9
    FM fmadd.s,  4, 2, 9
    FM fmadd.s, 10, 10, 5
    FM fmsub.s,  0, 1, 9
    FM fmsub.s,  9, 9, 8
    FM fmsub.s,  4, 2, 9
    FM fnmsub.s, 0, 1, 9
    FM fnmsub.s, 9, 9, 8
    FM fnmsub.s, 11, 12, 13
    FM fnmadd.s, 0, 1, 9
    FM fnmadd.s, 9, 9, 8
    FM fnmadd.s, 11, 12, 13
    ENDGROUP 36

/* ---------------- conversions ---------------- */
    GROUP fp_cvt
    FI fcvt.w.s,  0
    FI fcvt.w.s,  1
    FI fcvt.w.s, 14
    FI fcvt.w.s, 15
    FI fcvt.w.s,  6
    FI fcvt.w.s,  5
    FI fcvt.w.s, 12
    FI fcvt.wu.s, 0
    FI fcvt.wu.s, 1
    FI fcvt.wu.s, 15
    FI fcvt.wu.s, 4
    FI fcvt.wu.s, 14
    li    t0, -5
    fcvt.s.w ft2, t0
    FSTS  ft2
    STFLAGS
    li    t0, 0x7fffffff
    fcvt.s.w ft2, t0
    FSTS  ft2
    STFLAGS
    li    t0, 0x01000001                /* needs 25 bits: inexact */
    fcvt.s.w ft2, t0
    FSTS  ft2
    STFLAGS
    li    t0, 0xffffffff
    fcvt.s.wu ft2, t0
    FSTS  ft2
    STFLAGS
    li    t0, 5
    fcvt.s.wu ft2, t0
    FSTS  ft2
    STFLAGS
    ENDGROUP 48

/* ---------------- fmv, flw, fsw ---------------- */
    GROUP fp_move
    flw   ft0, 0*4(s10)
    fmv.x.w t2, ft0
    ST    t2
    flw   ft0, 1*4(s10)
    fmv.x.w t2, ft0
    ST    t2
    flw   ft0, 6*4(s10)
    fmv.x.w t2, ft0
    ST    t2
    li    t0, 0xdeadbeef
    fmv.w.x ft2, t0
    FSTS  ft2
    li    t0, 0x3fc00000
    fmv.w.x ft2, t0
    FSTS  ft2
    la    t4, fbuf
    flw   ft0, 11*4(s10)
    fsw   ft0, 0(t4)
    lw    t2, 0(t4)
    ST    t2
    fsw   ft0, 4(t4)
    flw   ft3, 4(t4)
    FSTS  ft3
    ENDGROUP 16

/* ---------------- static rounding modes ---------------- */
    .macro FBR op, rm, ia, ib
    flw   ft0, \ia*4(s10)
    flw   ft1, \ib*4(s10)
    \op   ft2, ft0, ft1, \rm
    FSTS  ft2
    STFLAGS
    .endm
    .macro FIR op, rm, ia
    flw   ft0, \ia*4(s10)
    \op   t2, ft0, \rm
    ST    t2
    STFLAGS
    .endm

    GROUP fp_round
    FBR fadd.s, rne, 9, 19
    FBR fadd.s, rtz, 9, 19
    FBR fadd.s, rdn, 9, 19
    FBR fadd.s, rup, 9, 19
    FBR fadd.s, rmm, 9, 19
    FBR fdiv.s, rne, 9, 13
    FBR fdiv.s, rtz, 9, 13
    FBR fdiv.s, rdn, 9, 13
    FBR fdiv.s, rup, 9, 13
    FBR fdiv.s, rmm, 9, 13
    FIR fcvt.w.s, rne, 14
    FIR fcvt.w.s, rtz, 14
    FIR fcvt.w.s, rdn, 14
    FIR fcvt.w.s, rup, 14
    FIR fcvt.w.s, rmm, 14
    FIR fcvt.w.s, rne, 16
    FIR fcvt.w.s, rdn, 16
    FIR fcvt.w.s, rup, 16
    FIR fcvt.w.s, rmm, 16
    /* dynamic rounding mode taken from frm */
    .macro FDYN rm
    csrwi frm, \rm
    flw   ft0, 9*4(s10)
    flw   ft1, 19*4(s10)
    fadd.s ft2, ft0, ft1
    FSTS  ft2
    STFLAGS
    .endm
    FDYN 0
    FDYN 1
    FDYN 2
    FDYN 3
    FDYN 4
    csrwi frm, 0
    ENDGROUP 56

/* ---------------- CSR instructions on fflags / frm / fcsr ---------------- */
    GROUP csr
    csrrwi t2, frm, 3                   /* returns the old value (0) */
    ST    t2
    csrr  t2, frm
    ST    t2
    csrrsi t2, frm, 4                   /* 3 -> 7 */
    ST    t2
    csrr  t2, frm
    ST    t2
    csrrci t2, frm, 3                   /* 7 -> 4 */
    ST    t2
    csrr  t2, frm
    ST    t2
    csrwi fflags, 0x1f
    csrr  t2, fflags
    ST    t2
    li    t1, 0x0a
    csrrc t2, fflags, t1                /* clear two flags */
    ST    t2
    csrr  t2, fflags
    ST    t2
    li    t1, 0x01
    csrrs t2, fflags, t1
    ST    t2
    csrrs t2, fflags, zero              /* read only */
    ST    t2
    li    t1, 0x65                      /* frm = 3, fflags = 5 */
    csrrw t2, fcsr, t1
    ST    t2
    csrr  t2, fcsr
    ST    t2
    csrr  t2, fflags
    ST    t2
    csrr  t2, frm
    ST    t2
    csrrwi t2, fcsr, 0
    ST    t2
    csrr  t2, fcsr
    ST    t2
    ENDGROUP 24

    END
