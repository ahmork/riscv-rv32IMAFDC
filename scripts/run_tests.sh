#!/bin/sh
# Run the full regression. Needs: iverilog (>= 11, -g2012) and python3.
# Optional: riscv64-unknown-elf-gcc/objdump (C-extension check) and spike (co-simulation).
# Usage: sh scripts/run_tests.sh [outdir]
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-$ROOT/build}
mkdir -p "$OUT"
RTL=$(find "$ROOT/rtl" -name '*.v' | sort)
IV="iverilog -g2012 -Wno-timescale -I$ROOT/rtl"
FAIL=0
check() { # check <label> <pass-pattern> <command...>
    label=$1; pat=$2; shift 2
    "$@" > "$OUT/last.log" 2>&1
    if grep -q -E "$pat" "$OUT/last.log" && ! grep -q -E "FAIL|ERRORS=[1-9]" "$OUT/last.log"; then
        echo "PASS  $label"
    else
        echo "FAIL  $label"; cat "$OUT/last.log"; FAIL=1
    fi
}

echo "== Core testbench: every RV32IMAFDC instruction, checked against Spike results =="
$IV -o "$OUT/tb_riscv_core.vvp" "$ROOT/tb/tb_riscv_core.v" $RTL || exit 1
vvp "$OUT/tb_riscv_core.vvp" +DIR="$ROOT/tests/core" | tee "$OUT/core.log" | grep -E "^(PASS|FAIL) |^ALL|^FAILED"
grep -q "^ALL .* PROGRAMS PASSED" "$OUT/core.log" || { FAIL=1; grep "FAIL" "$OUT/core.log"; }
check "instruction coverage" "coverage complete" python3 "$ROOT/tests/core/check_coverage.py"

echo "== FPU unit tests (vs. exact Python model) =="
$IV -o "$OUT/tb_fpu.vvp" "$ROOT/tests/fpu_unit/tb_fpu.v" $RTL || exit 1
for seed in 1 2 3; do
    (cd "$ROOT/tests/fpu_unit" && python3 gen.py $seed 300 vec.txt >/dev/null)
    check "fpu vectors, seed $seed" "TOTAL=[0-9]+ ERRORS=0" sh -c "cd $ROOT/tests/fpu_unit && vvp $OUT/tb_fpu.vvp | grep TOTAL"
done

echo "== Random integer programs vs. Python RV32 model =="
$IV -o "$OUT/tb_rnd.vvp" "$ROOT/tests/isa_random/tb_rnd.v" $RTL || exit 1
bad=0
for s in 1 2 3 4 5 6 7 8 9 10 11 12; do
    (cd "$ROOT/tests/isa_random" && python3 rvgen.py $s 500 >/dev/null)
    r=$(cd "$ROOT/tests/isa_random" && vvp "$OUT/tb_rnd.vvp" +PROG=rnd_prog.hex +CYC=5000 | grep -o "ERRORS=[0-9]*")
    [ "$r" = "ERRORS=0" ] || bad=$((bad+1))
done
if [ $bad -eq 0 ]; then echo "PASS  12 random programs"; else echo "FAIL  $bad of 12 random programs"; FAIL=1; fi

if command -v riscv64-unknown-elf-objdump >/dev/null 2>&1; then
    echo "== C extension: exhaustive decompressor check vs. binutils =="
    check "rvc_decomp, all 65536 halfwords" "mismatches: 0" sh "$ROOT/tests/rvc_unit/run_rvc_unit.sh"
else
    echo "SKIP  rvc_decomp exhaustive check (riscv64-unknown-elf-objdump not found)"
fi

if command -v spike >/dev/null 2>&1 && command -v riscv64-unknown-elf-gcc >/dev/null 2>&1; then
    echo "== Co-simulation against Spike (every register write, in order) =="
    export CPATH="$ROOT/tests/core"
    rm -f "$OUT/cosim.vvp"
    for p in "$ROOT"/tests/cosim/progs/* "$ROOT"/tests/core/suites/*.S; do
        VVP="$OUT/cosim.vvp" check "cosim $(basename "$p")" "PASS" sh "$ROOT/tests/cosim/run_cosim.sh" "$p" "$OUT/cosim_$(basename "$p")"
    done
else
    echo "SKIP  Spike co-simulation (spike / riscv64-unknown-elf-gcc not found)"
fi

[ $FAIL -eq 0 ] && echo "ALL TESTS PASSED" || { echo "SOME TESTS FAILED"; exit 1; }
