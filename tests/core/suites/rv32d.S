/* RV32D (double precision), including the single <-> double conversions.
   Every FP result is followed by the fflags it raised.
   Groups: fd_arith fd_sqrt_minmax fd_cmp_class fd_fma fd_cvt fd_move fd_round */
#include "common.inc"

    RESULTS fd_arith,       64
    RESULTS fd_sqrt_minmax, 80
    RESULTS fd_cmp_class,   64
    RESULTS fd_fma,         48
    RESULTS fd_cvt,         72
    RESULTS fd_move,        16
    RESULTS fd_round,       80

    .data
    .balign 8
d_vals:                                 /* index: value (low word, high word) */
    .word 0x00000000, 0x400c0000        /*  0:  3.5 */
    .word 0x00000000, 0xbff40000        /*  1: -1.25 */
    .word 0x00000000, 0x00000000        /*  2: +0 */
    .word 0x00000000, 0x80000000        /*  3: -0 */
    .word 0x00000000, 0x7ff00000        /*  4: +inf */
    .word 0x00000000, 0xfff00000        /*  5: -inf */
    .word 0x00000000, 0x7ff80000        /*  6: quiet NaN */
    .word 0x00000001, 0x7ff00000        /*  7: signalling NaN */
    .word 0x00000001, 0x00000000        /*  8: smallest subnormal */
    .word 0x00000000, 0x3ff00000        /*  9:  1.0 */
    .word 0xffffffff, 0x7fefffff        /* 10: largest finite */
    .word 0x54442d18, 0x400921fb        /* 11:  pi */
    .word 0x00000000, 0x3fe00000        /* 12:  0.5 */
    .word 0x00000000, 0x40080000        /* 13:  3.0 */
    .word 0x00000000, 0x40040000        /* 14:  2.5 */
    .word 0x20000000, 0x4202a05f        /* 15:  1e10 */
    .word 0x00000000, 0xc0040000        /* 16: -2.5 */
    .word 0x00000000, 0x3ca80000        /* 17: 1.5 * 2^-53 (rounding probe) */
    .word 0x00000000, 0x41dfffff        /* 18: 2147483647.5 -> rounds to 2^31 */
    .word 0x00000000, 0x00100000        /* 19: smallest normal */
s_vals:                                 /* single-precision inputs for fcvt.d.s */
    .word 0x40600000                    /*  0:  3.5 */
    .word 0x7f800001                    /*  1: signalling NaN */
    .word 0x00000001                    /*  2: subnormal */
    .word 0x7f7fffff                    /*  3: largest finite */
dbuf:    .word 0, 0, 0, 0

    BEGIN
    la    s10, d_vals
    la    s9,  s_vals

    .macro DB op, ia, ib                /* binary: result, fflags */
    fld   ft0, \ia*8(s10)
    fld   ft1, \ib*8(s10)
    \op   ft2, ft0, ft1
    FSTD  ft2
    STFLAGS
    .endm

    .macro DC op, ia, ib                /* comparison: integer result, fflags */
    fld   ft0, \ia*8(s10)
    fld   ft1, \ib*8(s10)
    \op   t2, ft0, ft1
    ST    t2
    STFLAGS
    .endm

    .macro DU op, ia                    /* unary FP -> FP */
    fld   ft0, \ia*8(s10)
    \op   ft2, ft0
    FSTD  ft2
    STFLAGS
    .endm

    .macro DI op, ia                    /* unary FP -> integer */
    fld   ft0, \ia*8(s10)
    \op   t2, ft0
    ST    t2
    STFLAGS
    .endm

    .macro DM op, ia, ib, ic            /* fused multiply-add family */
    fld   ft0, \ia*8(s10)
    fld   ft1, \ib*8(s10)
    fld   ft2, \ic*8(s10)
    \op   ft3, ft0, ft1, ft2
    FSTD  ft3
    STFLAGS
    .endm

    GROUP fd_arith
    DB fadd.d, 0, 1
    DB fadd.d, 4, 5
    DB fadd.d, 10, 10
    DB fadd.d, 7, 9
    DB fsub.d, 0, 1
    DB fsub.d, 4, 4
    DB fsub.d, 9, 8
    DB fsub.d, 6, 9
    DB fmul.d, 0, 1
    DB fmul.d, 2, 4
    DB fmul.d, 10, 10
    DB fmul.d, 8, 12
    DB fdiv.d, 0, 1
    DB fdiv.d, 9, 2
    DB fdiv.d, 2, 2
    DB fdiv.d, 9, 13
    ENDGROUP 64

    GROUP fd_sqrt_minmax
    DU fsqrt.d, 0
    DU fsqrt.d, 1
    DU fsqrt.d, 3
    DU fsqrt.d, 4
    DU fsqrt.d, 7
    DU fsqrt.d, 13
    DB fmin.d, 0, 1
    DB fmin.d, 2, 3
    DB fmin.d, 6, 9
    DB fmin.d, 7, 9
    DB fmax.d, 0, 1
    DB fmax.d, 2, 3
    DB fmax.d, 6, 9
    DB fmax.d, 7, 9
    DB fmin.d, 1, 16
    DB fmax.d, 1, 16
    fld   ft0, 0*8(s10)
    fld   ft1, 1*8(s10)
    fsgnj.d  ft2, ft0, ft1
    FSTD  ft2
    fsgnjn.d ft2, ft0, ft1
    FSTD  ft2
    fsgnjx.d ft2, ft0, ft1
    FSTD  ft2
    fmv.d ft2, ft1                      /* pseudo-instruction for fsgnj.d */
    FSTD  ft2
    fneg.d ft2, ft0
    FSTD  ft2
    fabs.d ft2, ft1
    FSTD  ft2
    ENDGROUP 80

    GROUP fd_cmp_class
    DC feq.d, 0, 1
    DC feq.d, 2, 3
    DC feq.d, 6, 9
    DC feq.d, 7, 9
    DC feq.d, 0, 0
    DC flt.d, 0, 1
    DC flt.d, 1, 0
    DC flt.d, 9, 0                      /* two positive operands */
    DC flt.d, 0, 9
    DC fle.d, 0, 9
    DC fle.d, 9, 0
    DC flt.d, 1, 16                     /* two negative operands */
    DC flt.d, 16, 1
    DC fle.d, 1, 16
    DC fle.d, 16, 1
    DC flt.d, 2, 3
    DC flt.d, 6, 9
    DC fle.d, 0, 1
    DC fle.d, 1, 0
    DC fle.d, 2, 3
    DC fle.d, 7, 9
    DI fclass.d, 0
    DI fclass.d, 1
    DI fclass.d, 2
    DI fclass.d, 3
    DI fclass.d, 4
    DI fclass.d, 5
    DI fclass.d, 6
    DI fclass.d, 7
    ENDGROUP 64

    GROUP fd_fma
    DM fmadd.d,  0, 1, 9
    DM fmadd.d,  4, 2, 9
    DM fmadd.d, 10, 10, 5
    DM fmsub.d,  0, 1, 9
    DM fmsub.d,  9, 9, 8
    DM fmsub.d,  4, 2, 9
    DM fnmsub.d, 0, 1, 9
    DM fnmsub.d, 9, 9, 8
    DM fnmsub.d, 11, 12, 13
    DM fnmadd.d, 0, 1, 9
    DM fnmadd.d, 9, 9, 8
    DM fnmadd.d, 11, 12, 13
    ENDGROUP 48

/* ---------------- conversions ---------------- */
    GROUP fd_cvt
    DI fcvt.w.d,  0
    DI fcvt.w.d,  1
    DI fcvt.w.d, 14
    DI fcvt.w.d, 15
    DI fcvt.w.d,  6
    DI fcvt.w.d,  5
    DI fcvt.w.d, 18
    DI fcvt.wu.d, 0
    DI fcvt.wu.d, 1
    DI fcvt.wu.d, 15
    DI fcvt.wu.d, 4
    DI fcvt.wu.d, 14
    li    t0, -5
    fcvt.d.w ft2, t0
    FSTD  ft2
    STFLAGS
    li    t0, 0x7fffffff
    fcvt.d.w ft2, t0
    FSTD  ft2
    STFLAGS
    li    t0, 0x80000000
    fcvt.d.w ft2, t0
    FSTD  ft2
    STFLAGS
    li    t0, 0xffffffff
    fcvt.d.wu ft2, t0
    FSTD  ft2
    STFLAGS
    li    t0, 5
    fcvt.d.wu ft2, t0
    FSTD  ft2
    STFLAGS
    /* double -> single */
    .macro D2S ia
    fld   ft0, \ia*8(s10)
    fcvt.s.d ft2, ft0
    FSTS  ft2
    STFLAGS
    .endm
    D2S 0
    D2S 1
    D2S 10
    D2S 17
    D2S 8
    D2S 7
    /* single -> double */
    .macro S2D ia
    flw   ft0, \ia*4(s9)
    fcvt.d.s ft2, ft0
    FSTD  ft2
    STFLAGS
    .endm
    S2D 0
    S2D 1
    S2D 2
    S2D 3
    ENDGROUP 72

/* ---------------- fld, fsd ---------------- */
    GROUP fd_move
    la    t4, dbuf
    fld   ft0, 11*8(s10)
    fsd   ft0, 0(t4)
    lw    t2, 0(t4)
    ST    t2
    lw    t2, 4(t4)
    ST    t2
    fld   ft1, 0(t4)
    FSTD  ft1
    fsd   ft0, 8(t4)
    fld   ft3, 8(t4)
    FSTD  ft3
    ENDGROUP 16

/* ---------------- rounding modes ---------------- */
    .macro DBR op, rm, ia, ib
    fld   ft0, \ia*8(s10)
    fld   ft1, \ib*8(s10)
    \op   ft2, ft0, ft1, \rm
    FSTD  ft2
    STFLAGS
    .endm
    .macro DIR op, rm, ia
    fld   ft0, \ia*8(s10)
    \op   t2, ft0, \rm
    ST    t2
    STFLAGS
    .endm

    GROUP fd_round
    DBR fadd.d, rne, 9, 17
    DBR fadd.d, rtz, 9, 17
    DBR fadd.d, rdn, 9, 17
    DBR fadd.d, rup, 9, 17
    DBR fadd.d, rmm, 9, 17
    DBR fdiv.d, rne, 9, 13
    DBR fdiv.d, rtz, 9, 13
    DBR fdiv.d, rdn, 9, 13
    DBR fdiv.d, rup, 9, 13
    DBR fdiv.d, rmm, 9, 13
    DIR fcvt.w.d, rne, 14
    DIR fcvt.w.d, rtz, 14
    DIR fcvt.w.d, rdn, 14
    DIR fcvt.w.d, rup, 14
    DIR fcvt.w.d, rmm, 14
    DIR fcvt.w.d, rdn, 16
    DIR fcvt.w.d, rup, 16
    DIR fcvt.w.d, rmm, 16
    .macro DDYN rm
    csrwi frm, \rm
    fld   ft0, 9*8(s10)
    fld   ft1, 17*8(s10)
    fadd.d ft2, ft0, ft1
    FSTD  ft2
    STFLAGS
    .endm
    DDYN 0
    DDYN 1
    DDYN 2
    DDYN 3
    DDYN 4
    csrwi frm, 0
    ENDGROUP 80

    END
