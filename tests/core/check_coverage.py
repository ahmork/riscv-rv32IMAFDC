#!/usr/bin/env python3
"""Reports which instructions of RV32IMAFDC (+Zicsr) the test programs contain.
Reads golden/*/mnemonics.txt (written by build_golden.py from the real disassembly).
Exit code 1 if any instruction supported by the core is missing."""
import glob, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
GROUPS = {
 "RV32I": "lui auipc jal jalr beq bne blt bge bltu bgeu lb lh lw lbu lhu sb sh sw addi slti sltiu xori ori andi slli srli srai "
          "add sub sll slt sltu xor srl sra or and fence",
 "M":     "mul mulh mulhsu mulhu div divu rem remu",
 "A":     "lr.w sc.w amoswap.w amoadd.w amoxor.w amoand.w amoor.w amomin.w amomax.w amominu.w amomaxu.w",
 "Zicsr": "csrrw csrrs csrrc csrrwi csrrsi csrrci",
 "F":     "flw fsw fmadd.s fmsub.s fnmsub.s fnmadd.s fadd.s fsub.s fmul.s fdiv.s fsqrt.s fsgnj.s fsgnjn.s fsgnjx.s fmin.s fmax.s "
          "fcvt.w.s fcvt.wu.s fmv.x.w feq.s flt.s fle.s fclass.s fcvt.s.w fcvt.s.wu fmv.w.x",
 "D":     "fld fsd fmadd.d fmsub.d fnmsub.d fnmadd.d fadd.d fsub.d fmul.d fdiv.d fsqrt.d fsgnj.d fsgnjn.d fsgnjx.d fmin.d fmax.d "
          "fcvt.s.d fcvt.d.s feq.d flt.d fle.d fclass.d fcvt.w.d fcvt.wu.d fcvt.d.w fcvt.d.wu",
 "C":     "c.addi4spn c.fld c.lw c.flw c.fsd c.sw c.fsw c.nop c.addi c.jal c.li c.addi16sp c.lui c.srli c.srai c.andi c.sub c.xor "
          "c.or c.and c.j c.beqz c.bnez c.slli c.fldsp c.lwsp c.flwsp c.jr c.mv c.jalr c.add c.fsdsp c.swsp c.fswsp",
}
# Not implemented by the core (no traps/exceptions): ecall, ebreak, c.ebreak, fence.i, wfi, mret...
seen = set()
for f in glob.glob(os.path.join(HERE, "golden", "*", "mnemonics.txt")):
    seen |= set(open(f).read().split())
missing_total = 0
for grp, names in GROUPS.items():
    names = names.split()
    miss = [n for n in names if n not in seen]
    missing_total += len(miss)
    print(f"{grp:6s} {len(names) - len(miss):3d}/{len(names):3d} instructions" + (f"   missing: {' '.join(miss)}" if miss else ""))
print("coverage complete" if not missing_total else f"{missing_total} instructions not covered")
sys.exit(1 if missing_total else 0)
