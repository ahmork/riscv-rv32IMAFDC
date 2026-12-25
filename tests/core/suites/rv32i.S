/* RV32I: every base integer instruction.
   Groups: alu_rr alu_imm upper mem branch jump */
#include "common.inc"

    RESULTS alu_rr,   40
    RESULTS alu_imm,  64
    RESULTS upper,     8
    RESULTS mem,      40
    RESULTS branch,   32
    RESULTS jump,      8

    .data
    .balign 8
buf:     .word 0x89abcdef, 0x01234567, 0xfedcba98, 0x76543210
scratch: .word 0, 0

    BEGIN

/* ---------------- register-register ALU ---------------- */
    .macro RR op
    li    t0, 0x7fffffff
    li    t1, 1
    \op   t2, t0, t1
    ST    t2
    li    t0, 0x80000000
    li    t1, 0xffffffff
    \op   t2, t0, t1
    ST    t2
    li    t0, 0xdeadbeef
    li    t1, 0x0000001f
    \op   t2, t0, t1
    ST    t2
    li    t0, 0x12345678
    li    t1, 0x12345678      /* equal operands */
    \op   t2, t0, t1
    ST    t2
    .endm

    GROUP alu_rr
    RR add
    RR sub
    RR sll
    RR slt
    RR sltu
    RR xor
    RR srl
    RR sra
    RR or
    RR and
    ENDGROUP 40

/* ---------------- register-immediate ALU ---------------- */
    .macro RI op, imm
    li    t0, 0x7fffffff
    \op   t2, t0, \imm
    ST    t2
    li    t0, 0x80000000
    \op   t2, t0, \imm
    ST    t2
    li    t0, 0xdeadbeef
    \op   t2, t0, \imm
    ST    t2
    .endm

    GROUP alu_imm
    RI addi,  1
    RI addi, -2048
    RI slti, -1
    RI slti,  2047
    RI sltiu, -1
    RI sltiu, 5
    RI xori,  0x555
    RI ori,  -256
    RI andi,  0x7f0
    RI slli,  1
    RI slli,  31
    RI srli,  1
    RI srli,  31
    RI srai,  1
    RI srai,  31
    ENDGROUP 64

/* ---------------- LUI / AUIPC ---------------- */
    GROUP upper
    lui   t0, 0x12345
    ST    t0
    lui   t0, 0xfffff
    ST    t0
    lui   t0, 0
    ST    t0
    auipc t0, 0
    auipc t1, 0
    sub   t2, t1, t0              /* two instructions apart: always 4 */
    ST    t2
    auipc t0, 1
    auipc t1, 0
    sub   t2, t0, t1              /* 0x1000 - 4 */
    ST    t2
    auipc t0, 0xfffff
    auipc t1, 0
    sub   t2, t0, t1
    ST    t2
    ENDGROUP 8

/* ---------------- loads and stores ---------------- */
    GROUP mem
    la    t0, buf
    lb    t1, 0(t0)
    ST    t1
    lb    t1, 1(t0)
    ST    t1
    lb    t1, 2(t0)
    ST    t1
    lb    t1, 3(t0)
    ST    t1
    lbu   t1, 0(t0)
    ST    t1
    lbu   t1, 3(t0)
    ST    t1
    lh    t1, 0(t0)
    ST    t1
    lh    t1, 2(t0)
    ST    t1
    lhu   t1, 0(t0)
    ST    t1
    lhu   t1, 2(t0)
    ST    t1
    lw    t1, 0(t0)
    ST    t1
    lw    t1, 8(t0)
    ST    t1
    lb    t1, 9(t0)               /* 0xfedcba98: byte 1 = 0xba */
    ST    t1
    lh    t1, 10(t0)
    ST    t1
    addi  t3, t0, 8
    lw    t1, -8(t3)              /* negative offset */
    ST    t1
    la    t4, scratch
    sw    zero, 0(t4)
    li    t5, 0x11
    sb    t5, 0(t4)
    li    t5, 0x22
    sb    t5, 1(t4)
    li    t5, 0x83
    sb    t5, 2(t4)
    li    t5, 0xf4
    sb    t5, 3(t4)
    lw    t1, 0(t4)
    ST    t1
    sw    zero, 0(t4)
    li    t5, 0xa5a5
    sh    t5, 0(t4)
    lw    t1, 0(t4)
    ST    t1
    li    t5, 0x8001
    sh    t5, 2(t4)
    lw    t1, 0(t4)
    ST    t1
    li    t5, 0xcafebabe
    sw    t5, 4(t4)
    lw    t1, 4(t4)
    ST    t1
    lh    t1, 6(t4)
    ST    t1
    addi  t3, t0, 8              /* stores with negative offsets */
    li    t5, 0xa1b2c3d4
    sw    t5, -4(t3)
    lw    t1, -4(t3)
    ST    t1
    li    t5, 0x5a
    sb    t5, -2(t3)
    sh    t5, -8(t3)
    lw    t1, -4(t3)
    ST    t1
    lw    t1, -8(t3)
    ST    t1
    fence
    ENDGROUP 40

/* ---------------- branches: 1 = taken, 0 = not taken ---------------- */
    .macro BR op, a, b
    li    t0, \a
    li    t1, \b
    li    t2, 1
    \op   t0, t1, 1f
    li    t2, 0
1:  ST    t2
    .endm

    GROUP branch
    BR beq,  5, 5
    BR beq,  5, 6
    BR bne,  5, 5
    BR bne,  5, 6
    BR blt, -1, 1
    BR blt,  1, -1
    BR bge, -1, 1
    BR bge,  1, -1
    BR bltu, -1, 1
    BR bltu, 1, -1
    BR bgeu, -1, 1
    BR bgeu, 1, -1
    BR bgeu, 7, 7
    BR blt,  0x80000000, 0x7fffffff
    BR bltu, 0x80000000, 0x7fffffff
    li    t0, 0                   /* backward branch: sum 1..5 */
    li    t1, 5
2:  add   t0, t0, t1
    addi  t1, t1, -1
    bnez  t1, 2b
    ST    t0
    ENDGROUP 32

/* ---------------- jumps ---------------- */
    GROUP jump
    jal   t3, 1f                  /* t3 = address of the next instruction */
    li    t0, 111                 /* skipped */
1:  auipc t4, 0
    sub   t5, t4, t3              /* size of the skipped instruction */
    ST    t5
    la    t0, 2f
    jalr  t4, 0(t0)
    li    t1, 222                 /* skipped */
2:  la    t6, 2b
    sub   t5, t0, t6
    ST    t5                      /* 0 */
    la    t0, 3f
    addi  t0, t0, 1               /* bit 0 must be cleared by jalr */
    jalr  t4, 0(t0)
    li    t1, 333                 /* skipped */
3:  auipc t5, 0
    sub   t5, t5, t4
    ST    t5
    li    a0, 5
    jal   ra, double_it           /* call / return */
    ST    a0
    jal   ra, double_it
    ST    a0
    la    t0, double_it
    jalr  ra, 0(t0)
    ST    a0
    ENDGROUP 8
    j     done

double_it:
    add   a0, a0, a0
    ret

done:
    END
