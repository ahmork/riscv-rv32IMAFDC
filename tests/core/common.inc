/* Shared macros for the all-instruction test programs.
   Each program stores every result into a named result block (RESULTS) in data RAM;
   the testbench compares the whole RAM with the golden image produced by Spike. */

    .set  _n, 0

    /* Open a result block: label res_<name>, <words> 32-bit words (zero initialised) */
    .macro RESULTS name, words
    .section .bss
    .balign 8
    .globl res_\name
res_\name:
    .space \words*4
    .size  res_\name, \words*4
    .previous
    .endm

    /* Start writing into block <name>; s11 = block base, _n = next word index */
    .macro GROUP name
    la    s11, res_\name
    .set  _n, 0
    .endm

    .macro ST reg                 /* store one integer result word */
    sw    \reg, _n*4(s11)
    .set  _n, _n+1
    .endm

    .macro FSTS freg              /* store a single-precision result (1 word) */
    fsw   \freg, _n*4(s11)
    .set  _n, _n+1
    .endm

    .macro FSTD freg              /* store a double-precision result (2 words, 8-byte aligned) */
    .if (_n & 1)
    .set  _n, _n+1
    .endif
    fsd   \freg, _n*4(s11)
    .set  _n, _n+2
    .endm

    /* Read and clear fflags, store the old value */
    .macro STFLAGS
    csrrw t5, fflags, zero
    ST    t5
    .endm

    /* Check the group did not overflow its block */
    .macro ENDGROUP words
    .if _n > \words
    .error "result block overflow"
    .endif
    .endm

    /* main() prologue / epilogue: crt0 calls main; keep ra in s0 */
    .macro BEGIN
    .text
    .globl main
main:
    mv    s0, ra
    .endm

    .macro END
    mv    ra, s0
    ret
    .endm
