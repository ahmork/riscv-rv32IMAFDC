// Shared constants for every FPU module: format select, field widths, rounding
// modes, fflags bit positions, and the layout of the flat 71-bit "unpacked float"
// vector used between the unpack stage and the arithmetic units.
`ifndef FP_DEFS_VH
`define FP_DEFS_VH

// ---- format select: 0 = single (F), 1 = double (D) ----
`define FMT_S 1'b0
`define FMT_D 1'b1

// ---- per-format field widths (picked with a ?: instead of an array) ----
// usage: wire [7:0] exp_w = fmt_exp_w(fmt);  -- see the functions below
`define S_EXP_W   8
`define S_FRAC_W  23
`define S_BIAS    127
`define D_EXP_W   11
`define D_FRAC_W  52
`define D_BIAS    1023

// ---- internal working precision: always double-sized ----
`define IEXP_W   13
`define IFRAC_W  52
`define IMANT_W  53    // 52 fraction bits + 1 implicit leading bit

// ---- rounding modes (RISC-V `rm` field encoding) ----
`define RM_RNE 3'b000   // round to nearest, ties to even (IEEE-754 default)
`define RM_RTZ 3'b001   // round toward zero (truncate)
`define RM_RDN 3'b010   // round down, toward -infinity
`define RM_RUP 3'b011   // round up, toward +infinity
`define RM_RMM 3'b100   // round to nearest, ties away from zero

// ---- fflags bit positions, inside a flat 5-bit vector [4:0] ----
`define FFLAG_NV 4   // invalid operation
`define FFLAG_DZ 3   // divide by zero
`define FFLAG_OF 2   // overflow
`define FFLAG_UF 1   // underflow
`define FFLAG_NX 0   // inexact (result had to be rounded)

// =============================================================================
// "unpacked_fp_t" as a flat bit vector, 71 bits wide:
//   bit [70]     sign
//   bits[69:57]  exp   (13-bit SIGNED unbiased exponent)
//   bits[56:4]   mant  (53-bit mantissa, mant[52]=implicit leading bit -> that's bit 56 of the full vector)
//   bit [3]      is_zero
//   bit [2]      is_inf
//   bit [1]      is_nan
//   bit [0]      is_snan
// Any module that needs to build or read one of these uses the macros below
// instead of hard-coded bit numbers.
// =============================================================================
`define UFP_W 71
`define UFP_SIGN(x)    x[70]
`define UFP_EXP(x)     x[69:57]
`define UFP_MANT(x)    x[56:4]
`define UFP_ISZERO(x)  x[3]
`define UFP_ISINF(x)   x[2]
`define UFP_ISNAN(x)   x[1]
`define UFP_ISSNAN(x)  x[0]
// builder: pack the 5 fields back into one 71-bit vector when DRIVING an
// unpacked_fp wire (used inside fp_unpack.v)
`define UFP_PACK(sign_v, exp_v, mant_v, z_v, i_v, n_v, sn_v) \
        {sign_v, exp_v, mant_v, z_v, i_v, n_v, sn_v}

`endif
