# RV32IMAFDC 5-stage pipelined processor

![CI](../../actions/workflows/ci.yml/badge.svg)
 
This is an extended version of 5-stage pipelined RISC-V RV32I core with extentions Atomic, Mul/Div, Float/Double-float, Compress written in Verilog. Signal names follow the `<Name><Stage>` convention used in Harris & Harris, *Digital Design and Computer Architecture: RISC-V Edition* (`PCF`, `InstrD`, `RD1E`, `ALUResultM`,
`ResultW`, ...), so the code reads like the textbook pipeline. The diagram below was drawn for this design.

![Pipeline diagram](docs/pipeline_diagram.svg)

## Features

| | |
|---|---|
| ISA | RV32I, M (mul/div), A (LR/SC/AMO), F, D, C, Zicsr (fflags/frm/fcsr) |
| Pipeline | Fetch, Decode, Execute, Memory, Writeback |
| Hazards | Full forwarding, load-use stall, branch flush, stall for DIV/REM/FDIV/FSQRT |
| FPU | Single and double precision, fused multiply-add, all five rounding modes, fflags |
| Compressed | 16-bit instructions expanded in Fetch, any halfword alignment |

## Verification

`sh scripts/run_tests.sh` runs:

- **`tb/tb_riscv_core.v`**, the single core testbench. It runs six programs that together contain all 149
  instructions of RV32I, M, A, F, D, C and Zicsr, plus pipeline hazard cases, and compares the final data RAM and
  all registers with golden results produced by Spike (see `tests/core/README.md`).
- an instruction-coverage check of those programs
- about 29,000 FPU vectors against an exact Python model
- 12 random RV32 programs against a Python reference model
- all 65,536 16-bit encodings of the C decompressor against GNU binutils
- lockstep co-simulation against Spike (every register write, in order), including random mixed 16/32-bit programs

Requirements: `iverilog` (11 or newer) and `python3`. The C-extension and Spike tests run when
`riscv64-unknown-elf-gcc` / `objdump` and `spike` are on the PATH.
`python3 tests/core/mutate_core.py` injects 35 deliberate bugs into a copy of the RTL and checks that the core
testbench fails on every one.

## Repository layout

```
rtl/        all design files (core, hazard unit, M/A/C units, CSRs, and the fpu_top + fp_* FPU)
tb/         tb_riscv_core.v, the core testbench
tests/      test programs and golden results (core/), FPU, random and co-simulation tests
docs/       architecture notes and the pipeline diagram
scripts/    regression runner
```

Start with `docs/ARCHITECTURE.md` for the block list and the signal glossary, then `rtl/riscv_core.v`.

## Running a program

`instruction_memory` loads the hex file given with `+PROG=<file>` (one 32-bit word per line) and `data_memory`
can be preloaded with `+DATA=<file>`. Both are 4 KB.

## Known limitations

- No traps or exceptions: illegal instructions, ECALL and EBREAK execute as no-ops, and there is no `misa` CSR.
- Halfword and word data accesses must be naturally aligned.
- Instruction ROM and data RAM are 4 KB each.
- Simulation only; the design has not been synthesised or run on an FPGA.

## License

MIT, see `LICENSE`.
