/* RV32C: every compressed instruction, plus 32-bit instructions at halfword-aligned addresses.
   Groups: c_int c_mem c_flow c_fp */
#include "common.inc"

    RESULTS c_int,  24
    RESULTS c_mem,  24
    RESULTS c_flow, 40
    RESULTS c_fp,   40

    .data
    .balign 8
cbuf:   .word 0x11223344, 0x55667788, 0x99aabbcc, 0xddeeff00
        .word 0x01020304, 0x05060708, 0x090a0b0c, 0x0d0e0f10
cfp:    .word 0x40600000, 0x3f800000          /* 3.5f, 1.0f */
        .word 0x00000000, 0x400c0000          /* 3.5 */
        .word 0x00000000, 0xbff40000          /* -1.25 */
cout:   .word 0, 0, 0, 0, 0, 0, 0, 0

    .text
    .globl main
main:
    c.mv  x6, x1                        /* save ra in t1 (x6) */

/* ---------------- arithmetic and logic ---------------- */
    GROUP c_int
    c.addi4spn x8, sp, 16
    sub   t0, x8, sp
    ST    t0                            /* 16 */
    c.li  x9, 17
    c.addi x9, 5
    c.addi x9, -30
    ST    x9                            /* -8 */
    c.lui x10, 5
    ST    x10                           /* 0x5000 */
    c.lui x11, 0xfffff
    ST    x11                           /* 0xfffff000 */
    c.addi16sp sp, 32
    c.addi16sp sp, -64
    c.addi16sp sp, 32
    mv    t0, sp
    c.addi16sp sp, 16
    sub   t0, sp, t0
    c.addi16sp sp, -16
    ST    t0                            /* 16 */
    li    x9, 0x80000f01
    c.slli x9, 3
    ST    x9
    li    x9, 0x80000f01
    c.srli x9, 4
    ST    x9
    li    x9, 0x80000f01
    c.srai x9, 4
    ST    x9
    li    x9, 0x12345678
    c.andi x9, 0x1f
    ST    x9
    li    x9, 0x12345678
    c.andi x9, -16
    ST    x9
    li    x10, 0x0ff00ff0
    li    x11, 0x00ffff00
    c.mv  x12, x10
    ST    x12
    c.add x12, x11
    ST    x12
    c.mv  x12, x10
    c.sub x12, x11
    ST    x12
    c.mv  x12, x10
    c.xor x12, x11
    ST    x12
    c.mv  x12, x10
    c.or  x12, x11
    ST    x12
    c.mv  x12, x10
    c.and x12, x11
    ST    x12
    c.nop
    c.nop
    ST    x12
    ENDGROUP 24

/* ---------------- loads and stores ---------------- */
    GROUP c_mem
    la    x8, cbuf
    c.lw  x9, 0(x8)
    ST    x9
    c.lw  x9, 28(x8)
    ST    x9
    c.lw  x9, 4(x8)
    c.lw  x10, 8(x8)
    c.add x9, x10
    ST    x9                            /* load results used straight away */
    la    x12, cout
    c.sw  x9, 0(x12)
    c.sw  x10, 12(x12)
    c.lw  x11, 12(x12)
    ST    x11
    c.lw  x11, 0(x12)
    ST    x11
    c.swsp x9, 8(sp)
    c.lwsp x10, 8(sp)
    ST    x10
    c.swsp x11, 12(sp)
    c.lwsp x13, 12(sp)
    ST    x13
    lw    x14, 12(sp)
    ST    x14
    ENDGROUP 24

/* ---------------- jumps and branches ---------------- */
    GROUP c_flow
    li    x10, 0
    c.jal 1f                            /* link = pc + 2 */
    c.addi x10, 20                      /* executed after the return */
    j     2f
1:  mv    x9, x1
    c.jr  x1
2:  la    x11, 2b
    la    x12, 3f
    c.jalr x12                          /* indirect call, link = pc + 2 */
    c.addi x10, 7
    j     4f
3:  mv    x13, x1
    c.jr  x1
4:  sub   x9, x13, x9
    ST    x10
    ST    x9
    c.j   5f
    c.addi x10, 30                      /* skipped */
    c.addi x10, 30
5:  c.li  x14, 3
6:  c.addi x10, 5
    c.addi x14, -1
    c.bnez x14, 6b                      /* taken twice, then falls through */
    ST    x10
    c.li  x14, 0
    c.beqz x14, 7f                      /* taken */
    c.addi x10, 1
7:  c.li  x14, 1
    c.beqz x14, 8f                      /* not taken */
    c.addi x10, 2
8:  c.bnez x14, 9f                      /* taken */
    c.addi x10, 4
9:  c.li  x14, 0
    c.bnez x14, 10f                     /* not taken */
    c.addi x10, 8
10: ST    x10
    /* 32-bit instructions starting on a halfword boundary */
    .balign 4
    c.nop
    .option push
    .option norvc
    addi  x10, x10, 1                   /* pc % 4 == 2 */
    lw    x11, 0(sp)
    sw    x10, 0(sp)
    lw    x12, 0(sp)
    jal   x13, 11f                      /* jump from, and to, a halfword-aligned address */
    addi  x10, x10, 50                  /* skipped */
11: .option pop
    c.nop
    c.nop
    .option push
    .option norvc
    bne   x10, x12, 12f                 /* not taken */
    beq   x10, x12, 13f                 /* taken, 32-bit branch at pc % 4 == 2 */
12: addi  x10, x10, 60                  /* skipped */
13: .option pop
    ST    x10
    ST    x12
    sub   x13, x13, x13
    ST    x13
    la    x14, 14f
    c.nop
    .option push
    .option norvc
    jalr  x15, 0(x14)                   /* 32-bit jalr at pc % 4 == 2 */
    addi  x10, x10, 70                  /* skipped */
14: .option pop
    c.nop
    ST    x10
    ENDGROUP 40

/* ---------------- compressed floating-point loads and stores ---------------- */
    GROUP c_fp
    la    x8, cfp
    c.flw f8, 0(x8)
    c.flw f9, 4(x8)
    fadd.s f10, f8, f9
    FSTS  f10
    la    x9, cout
    c.fsw f10, 0(x9)
    c.fsw f9, 4(x9)
    lw    x10, 0(x9)
    ST    x10
    lw    x10, 4(x9)
    ST    x10
    c.fld f8, 8(x8)
    c.fld f9, 16(x8)
    fadd.d f10, f8, f9
    FSTD  f10
    c.fsd f10, 8(x9)
    c.fsd f9, 16(x9)
    lw    x10, 8(x9)
    ST    x10
    lw    x10, 12(x9)
    ST    x10
    lw    x10, 16(x9)
    ST    x10
    lw    x10, 20(x9)
    ST    x10
    c.fsdsp f10, 24(sp)
    c.fldsp f11, 24(sp)
    FSTD  f11
    c.fswsp f9, 40(sp)
    c.flwsp f12, 40(sp)
    FSTS  f12
    c.fsdsp f9, 48(sp)
    c.fldsp f13, 48(sp)
    fmul.d f14, f13, f11
    FSTD  f14
    ENDGROUP 40

    c.mv  x1, x6
    c.jr  x1
