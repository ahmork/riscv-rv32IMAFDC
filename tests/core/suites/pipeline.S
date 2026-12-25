/* Pipeline hazards: forwarding from every stage, load-use stalls, branch/jump flushes,
   multi-cycle MUL/DIV/FDIV/FSQRT stalls, FP forwarding and integer <-> FP transfers.
   Dependent instructions are deliberately placed back to back.
   Groups: hz_fwd hz_load hz_ctrl hz_muldiv hz_fp */
#include "common.inc"

    RESULTS hz_fwd,    24
    RESULTS hz_load,   24
    RESULTS hz_ctrl,   24
    RESULTS hz_muldiv, 32
    RESULTS hz_fp,     104

    .data
    .balign 8
hbuf:   .word 5, 7, 11, 13, 0, 0
hptr:   .word 0, 0, 0, 0
hfp:    .word 0x40000000, 0x40400000, 0x3f800000, 0x41200000      /* 2.0f 3.0f 1.0f 10.0f */
hfd:    .word 0x00000000, 0x40000000, 0x00000000, 0x40080000      /* 2.0 3.0 */
hscr:   .word 0, 0, 0, 0

    BEGIN

/* ---------------- forwarding ---------------- */
    GROUP hz_fwd
    li    t0, 3
    add   t1, t0, t0                    /* EX/MEM -> EX, both operands */
    add   t2, t1, t0                    /* t1 from MEM, t0 from WB */
    add   t3, t2, t1                    /* t2 from MEM, t1 from WB */
    ST    t1
    ST    t2
    ST    t3
    li    t0, 10
    nop
    add   t1, t0, t0                    /* MEM/WB -> EX */
    addi  t4, t1, 1
    ST    t4
    add   zero, t0, t0                  /* writes to x0 must never be forwarded */
    add   t1, zero, zero
    ST    t1
    add   t1, zero, t0
    ST    t1
    li    t0, 1
    add   t0, t0, t0
    add   t0, t0, t0
    add   t0, t0, t0
    add   t0, t0, t0
    add   t0, t0, t0
    ST    t0                            /* 32 */
    li    t1, 6
    sub   t2, t1, t0
    sub   t3, t2, t1
    sub   t4, t3, t2
    ST    t4
    la    t5, hscr
    li    t1, 0x77
    sw    t1, 0(t5)                     /* store data forwarded from the previous instruction */
    addi  t1, t1, 1
    sw    t1, 4(t5)
    lw    t2, 0(t5)
    lw    t3, 4(t5)
    ST    t2
    ST    t3
    li    t1, 5
    slli  t2, t1, 2
    xor   t3, t2, t1
    and   t4, t3, t2
    or    t6, t4, t3
    ST    t6
    ENDGROUP 24

/* ---------------- load-use ---------------- */
    GROUP hz_load
    la    t0, hbuf
    lw    t1, 0(t0)
    add   t2, t1, t1                    /* load-use stall */
    ST    t2
    lw    t1, 4(t0)
    sw    t1, 16(t0)                    /* loaded value stored immediately */
    lw    t3, 16(t0)
    ST    t3
    lw    t1, 8(t0)
    lw    t2, 12(t0)
    add   t3, t1, t2
    ST    t3
    la    t4, hptr
    addi  t5, t4, 8
    sw    t5, 0(t4)                     /* pointer chase: the loaded value is an address */
    lw    t1, 0(t4)
    lw    t2, 0(t1)
    ST    t2
    lb    t1, 4(t0)
    add   t2, t1, t1
    ST    t2
    lhu   t1, 8(t0)
    addi  t2, t1, 1
    ST    t2
    lw    t1, 0(t0)
    beq   t1, t1, 1f                    /* branch compares a just-loaded value */
    li    t2, 99
1:  ST    t1
    lw    t1, 0(t0)
    li    t2, 5
    bne   t1, t2, 2f
    li    t3, 1
    j     3f
2:  li    t3, 2
3:  ST    t3
    ENDGROUP 24

/* ---------------- branch and jump flushes ---------------- */
    GROUP hz_ctrl
    la    t5, hscr
    sw    zero, 0(t5)
    li    t3, 0
    li    t0, 4
    li    t1, 4
    beq   t0, t1, 1f                    /* taken: the next instructions must not execute */
    addi  t3, t3, 100
    sw    t0, 0(t5)
    addi  t3, t3, 100
1:  ST    t3
    lw    t2, 0(t5)
    ST    t2                            /* still 0: the wrong-path store was flushed */
    li    t3, 0
    jal   t4, 2f
    addi  t3, t3, 100
    addi  t3, t3, 100
2:  ST    t3
    la    t0, 3f
    li    t3, 0
    jalr  t4, 0(t0)
    addi  t3, t3, 100
    sw    t0, 4(t5)
3:  ST    t3
    lw    t2, 4(t5)
    ST    t2
    li    t0, 1
    addi  t1, t0, 1
    bne   t1, t0, 4f                    /* operand produced by the preceding instruction */
    li    t3, 55
    j     5f
4:  li    t3, 66
5:  ST    t3
    li    t0, 0
    li    t1, 3
6:  addi  t0, t0, 2
    addi  t1, t1, -1
    bnez  t1, 6b                        /* loop: every taken branch flushes two instructions */
    ST    t0
    ENDGROUP 24

/* ---------------- multi-cycle multiply / divide ---------------- */
    GROUP hz_muldiv
    li    t0, 123
    li    t1, 45
    mul   t2, t0, t1
    add   t3, t2, t2                    /* uses the product immediately */
    ST    t3
    div   t2, t0, t1
    add   t3, t2, t0                    /* uses the quotient immediately */
    ST    t3
    rem   t4, t0, t1
    ST    t4
    div   t2, t0, t1
    li    t5, 77                        /* independent instructions behind a divide */
    addi  t5, t5, 1
    ST    t5
    ST    t2
    mul   t2, t0, t1
    mul   t3, t2, t1                    /* mul -> mul */
    ST    t3
    divu  t2, t0, t1
    divu  t3, t0, t2                    /* div -> div */
    ST    t3
    div   t2, t0, t1
    mul   t3, t2, t2                    /* div -> mul */
    ST    t3
    la    t6, hbuf
    lw    t1, 4(t6)
    mul   t2, t1, t1                    /* load -> mul */
    ST    t2
    div   t2, t0, zero                  /* divide by zero, result used at once */
    addi  t3, t2, 1
    ST    t3
    li    t1, 6
    div   t2, t0, t1
    beq   t2, t2, 1f                    /* branch on a divide result */
    li    t3, 1
1:  ST    t2
    mulh  t2, t0, t1
    sw    t2, 20(t6)                    /* store the product immediately */
    lw    t3, 20(t6)
    ST    t3
    li    t1, 3
    divu  t2, t0, t1
    li    t4, 4
    remu  t3, t0, t4
    add   t5, t2, t3
    ST    t5
    ENDGROUP 32

/* ---------------- floating-point pipeline ---------------- */
    GROUP hz_fp
    la    t6, hfp
    flw   ft0, 0(t6)                    /* 2.0 */
    flw   ft1, 4(t6)                    /* 3.0 */
    fadd.s ft2, ft0, ft1
    fmul.s ft3, ft2, ft2                /* EX -> EX forwarding */
    fsub.s ft4, ft3, ft0
    FSTS  ft2
    FSTS  ft3
    FSTS  ft4
    flw   ft5, 8(t6)
    fadd.s ft6, ft5, ft5                /* FP load-use stall */
    FSTS  ft6
    fdiv.s ft7, ft1, ft0
    fadd.s ft8, ft7, ft7                /* uses the divide result at once */
    FSTS  ft8
    fsqrt.s ft9, ft3
    fmul.s ft10, ft9, ft1
    FSTS  ft10
    fmadd.s ft11, ft0, ft1, ft5
    fmadd.s ft11, ft11, ft1, ft0        /* accumulator forwarded */
    FSTS  ft11
    fadd.s ft2, ft0, ft1
    fmadd.s ft3, ft0, ft1, ft2          /* rs3 produced by the previous instruction */
    FSTS  ft3
    fmul.s ft2, ft0, ft1
    nop
    fmsub.s ft3, ft0, ft1, ft2          /* rs3 produced two instructions earlier */
    FSTS  ft3
    fcvt.w.s t0, ft10
    addi  t1, t0, 1                     /* FP -> integer forwarding */
    ST    t1
    fmv.x.w t0, ft3
    add   t1, t0, t0
    ST    t1
    li    t0, 7
    fcvt.s.w ft2, t0
    fadd.s ft3, ft2, ft2                /* integer -> FP forwarding */
    FSTS  ft3
    li    t0, 0x40a00000
    fmv.w.x ft2, t0
    fmul.s ft3, ft2, ft1
    FSTS  ft3
    feq.s t0, ft2, ft2
    bnez  t0, 1f                        /* branch on an FP compare */
    li    t1, 1
    j     2f
1:  li    t1, 2
2:  ST    t1
    la    t5, hscr
    fadd.s ft4, ft0, ft1
    fsw   ft4, 0(t5)                    /* store data forwarded from the FPU */
    lw    t2, 0(t5)
    ST    t2
    la    t4, hfd
    fld   ft0, 0(t4)
    fld   ft1, 8(t4)
    fmul.d ft2, ft0, ft1
    fadd.d ft3, ft2, ft2
    fsd   ft3, 8(t5)
    fld   ft4, 8(t5)
    FSTD  ft4
    fdiv.d ft5, ft1, ft0
    fsqrt.d ft6, ft5
    fsub.d ft7, ft6, ft5
    FSTD  ft7
    fadd.d ft8, ft0, ft1
    fnmadd.d ft9, ft0, ft1, ft8         /* rs3 forwarded in double precision */
    FSTD  ft9
    STFLAGS                             /* flags of everything above */
    li    t0, 0x3f800000
    fmv.w.x ft0, t0
    li    t0, 0x33c00000
    fmv.w.x ft1, t0
    fadd.s ft2, ft0, ft1
    csrrw t2, fflags, zero              /* CSR read right behind an FP op */
    ST    t2
    FSTS  ft2
    csrwi frm, 3
    fadd.s ft2, ft0, ft1                /* dynamic rounding mode set just before */
    FSTS  ft2
    STFLAGS
    csrwi frm, 0
    la    t6, hfp
    flw   ft0, 12(t6)
    fcvt.w.s t1, ft0
    la    t4, hscr
    sw    t1, 12(t4)
    lw    t2, 12(t4)
    ST    t2
    ENDGROUP 104

    END
