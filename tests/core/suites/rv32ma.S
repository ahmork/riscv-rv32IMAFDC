/* RV32M (multiply/divide) and RV32A (LR/SC and AMOs).
   Groups: muldiv amo */
#include "common.inc"

    RESULTS muldiv, 64
    RESULTS amo,    48

    .data
    .balign 8
amo_w:   .word 0
amo_w2:  .word 0x55

    BEGIN

    .macro MD op
    li    t0, 0x7fffffff
    li    t1, 2
    \op   t2, t0, t1
    ST    t2
    li    t0, 0x80000000
    li    t1, 0xffffffff               /* most negative / -1: signed overflow */
    \op   t2, t0, t1
    ST    t2
    li    t0, 0xdeadbeef
    li    t1, 0x00012345
    \op   t2, t0, t1
    ST    t2
    li    t0, -7
    li    t1, 2
    \op   t2, t0, t1
    ST    t2
    li    t0, 7
    li    t1, 0                        /* divide by zero */
    \op   t2, t0, t1
    ST    t2
    li    t0, 0xffffffff
    li    t1, 0xffffffff
    \op   t2, t0, t1
    ST    t2
    li    t0, 0
    li    t1, 5
    \op   t2, t0, t1
    ST    t2
    li    t0, 100
    li    t1, -7
    \op   t2, t0, t1
    ST    t2
    .endm

    GROUP muldiv
    MD mul
    MD mulh
    MD mulhsu
    MD mulhu
    MD div
    MD divu
    MD rem
    MD remu
    ENDGROUP 64

/* ---------------- atomics ---------------- */
    /* AMO: old value returned in rd, memory updated; rs2 = 0xfffffffd, memory = 5 */
    .macro AMO op
    la    t0, amo_w
    li    t1, 5
    sw    t1, 0(t0)
    li    t1, 0xfffffffd
    \op   t2, t1, (t0)
    ST    t2                           /* old memory value */
    lw    t3, 0(t0)
    ST    t3                           /* new memory value */
    .endm

    GROUP amo
    AMO amoswap.w
    AMO amoadd.w
    AMO amoxor.w
    AMO amoand.w
    AMO amoor.w
    AMO amomin.w
    AMO amomax.w
    AMO amominu.w
    AMO amomaxu.w
    AMO amoadd.w.aqrl
    /* LR/SC pairs */
    la    t0, amo_w
    la    t4, amo_w2
    li    t1, 0x1234
    sw    t1, 0(t0)
    lr.w  t2, (t0)
    ST    t2
    li    t1, 0x4321
    sc.w  t3, t1, (t0)                 /* succeeds: rd = 0 */
    ST    t3
    lw    t3, 0(t0)
    ST    t3
    lr.w  t2, (t0)
    sc.w  t3, t1, (t4)                 /* different address: fails, rd = 1 */
    ST    t3
    lw    t3, 4(t0)
    ST    t3                           /* amo_w2 unchanged */
    sc.w  t3, t1, (t0)                 /* no reservation left after the failed sc */
    ST    t3
    lr.w.aq t2, (t0)
    sc.w.rl t3, t1, (t0)
    ST    t3
    /* AMO result used immediately by the next instruction (forwarding) */
    li    t1, 10
    sw    t1, 0(t0)
    li    t1, 3
    amoadd.w t2, t1, (t0)
    add   t3, t2, t2
    ST    t3
    ENDGROUP 48

    END
