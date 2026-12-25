# Core tests: every instruction, one testbench

`tb/tb_riscv_core.v` is the single testbench for the core. It runs the six programs listed in
`suites.txt`, one after another, and checks each against golden results recorded from Spike.
The core has only 4 KB of instruction ROM and 4 KB of data RAM, which is why the instructions are split over
several programs.

| Program | Covers |
|---|---|
| `rv32i` | all base integer instructions: ALU, immediates, LUI/AUIPC, loads/stores, branches, jumps |
| `rv32ma` | multiply/divide (including divide by zero and overflow) and LR/SC/AMO |
| `rv32f` | single-precision FP, special values, all rounding modes, fflags/frm/fcsr CSR instructions |
| `rv32d` | double-precision FP and the single/double conversions |
| `rv32c` | every compressed instruction, plus 32-bit instructions at halfword-aligned addresses |
| `pipeline` | forwarding from every stage, load-use, branch flushes, MUL/DIV/FDIV/FSQRT stalls, FP forwarding |

Each program stores every result in a named result block in data RAM. After the program finishes, the testbench
compares the whole RAM and all 31 integer and 32 FP registers with the golden files, and reports mismatches by
block (for example `rv32i/branch`).

```sh
sh scripts/run_tests.sh                 # whole regression (includes this testbench)
python3 tests/core/check_coverage.py    # which of the 149 instructions are in the programs
python3 tests/core/mutate_core.py       # inject 35 bugs, check the testbench fails on each
```

## Files

```
suites.txt          programs to run, one per line
suites/*.S          the test programs (assembly, shared macros in common.inc)
golden/<name>/      text.hex data.hex ram.hex xregs.hex fregs.hex groups.txt mnemonics.txt
build_golden.py     rebuilds golden/ (needs riscv64-unknown-elf-gcc and spike)
check_coverage.py   instruction coverage report
mutate_core.py      mutation test of the testbench (needs only iverilog)
```

The golden files are committed, so running the testbench needs only `iverilog`.

## Adding or changing a test

1. Edit or add `suites/<name>.S`. Open a result block with `RESULTS <block>, <words>`, select it with
   `GROUP <block>`, and store each result with `ST` (integer), `FSTS` (single) or `FSTD` (double).
   `STFLAGS` stores and clears fflags.
2. Add the name to `suites.txt`.
3. Run `python3 tests/core/build_golden.py`. It assembles the programs, runs them on Spike and rewrites `golden/`.
4. Run `sh scripts/run_tests.sh`.

The golden results come from Spike, not from the RTL, so a failing comparison means the core disagrees
with the reference model. Programs must keep to what the core implements: no traps (ECALL/EBREAK),
naturally aligned accesses, and the 4 KB memory limits.
