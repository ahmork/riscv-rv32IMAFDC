#!/usr/bin/env python3
"""Mutation test for tb_riscv_core: inject one deliberate bug at a time into a copy of the RTL and
check that the testbench reports FAILED. Needs only iverilog. Usage: python3 tests/core/mutate_core.py"""
import os, shutil, subprocess, sys, tempfile
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
M = [  # (description, file, original text, mutated text)
 ("SRA behaves as SRL",                    "alu.v", "$signed(SrcAE) >>> SrcBE[4:0]", "SrcAE >> SrcBE[4:0]"),
 ("SLTU uses <=",                          "alu.v", "(SrcAE < SrcBE) ? 32'b1", "(SrcAE <= SrcBE) ? 32'b1"),
 ("ALU SUB acts as ADD",                   "alu.v", "`ALU_SUB:  ALUOutE = SrcAE - SrcBE;", "`ALU_SUB:  ALUOutE = SrcAE + SrcBE;"),
 ("no WB->EX forwarding on operand A",     "hazard_unit.v", "ForwardAE = `FWD_W;", "ForwardAE = `FWD_NONE;"),
 ("no MEM->EX forwarding on operand B",    "hazard_unit.v", "ForwardBE = `FWD_M;", "ForwardBE = `FWD_NONE;"),
 ("no load-use stall",                     "hazard_unit.v", "wire LwStall = ResultSrcE0 &&", "wire LwStall = 1'b0 &&"),
 ("no FP load-use stall",                  "hazard_unit.v", "wire FlwStall = ResultSrcE0 &&", "wire FlwStall = 1'b0 &&"),
 ("no CSR/FP-flag stall",                  "hazard_unit.v", "wire CSRStall = CSRD &&", "wire CSRStall = 1'b0 &&"),
 ("no IF/ID flush on branch",              "hazard_unit.v", "assign FlushD = PCSrcE;", "assign FlushD = 1'b0;"),
 ("no ID/EX flush on branch",              "hazard_unit.v", "assign FlushE = (DataStall || PCSrcE) && !ExecBusy;", "assign FlushE = DataStall && !ExecBusy;"),
 ("no FP forwarding of rs3 from MEM",      "hazard_unit.v", "if ((Rs3E == RdM) && FRegWriteM)", "if (1'b0)"),
 ("no stall while mul/div or FDIV busy",   "hazard_unit.v", "assign StallF = DataStall | ExecBusy;", "assign StallF = DataStall;"),
 ("BGEU condition inverted",               "riscv_core.v", "3'b111:  BranchCondE = !LessThanUE;", "3'b111:  BranchCondE = LessThanUE;"),
 ("BGE condition inverted",                "riscv_core.v", "3'b101:  BranchCondE = !LessThanE;", "3'b101:  BranchCondE = LessThanE;"),
 ("LH zero-extends",                       "riscv_core.v", "{{16{LoadHalfM[15]}}, LoadHalfM}", "{16'b0, LoadHalfM}"),
 ("SH upper half stored wrongly",          "riscv_core.v", "{WriteDataM[15:0], ReadDataM[15:0]}", "{WriteDataM[7:0], 8'b0, ReadDataM[15:0]}"),
 ("JALR target keeps bit 0",               "riscv_core.v", "{ALUOutE[31:1], 1'b0}", "ALUOutE"),
 ("link address always PC+4",              "riscv_core.v", ".b(IsCompressedF ? 32'd2 : 32'd4)", ".b(32'd4)"),
 ("atomic result not forwarded/written",   "riscv_core.v", "assign ALUResultFinalM = AtomicM ? AtomicResultM : ALUResultM;", "assign ALUResultFinalM = ALUResultM;"),
 ("CSR immediate form uses rs1 value",     "riscv_core.v", ".CSRSrcE(Funct3E[2] ? {27'b0, Rs1E} : SrcAE)", ".CSRSrcE(SrcAE)"),
 ("compressed detect uses ==00 only",      "riscv_core.v", "(FetchWindowF[1:0] != 2'b11)", "(FetchWindowF[1:0] == 2'b00)"),
 ("S-type immediate low bits scrambled",    "extend.v", "InstrD[31:25], InstrD[11:7]};", "InstrD[31:25], InstrD[7], InstrD[11:8]};"),
 ("AMO address gets an immediate",         "main_decoder.v", "ImmSrcD   = `IMM_ZERO;\n            AtomicD", "ImmSrcD   = `IMM_I;\n            AtomicD"),
 ("MULHSU treated as MULHU",               "mul_div.v", "(funct3==F3_MULHSU)? mulhsuhi", "(funct3==F3_MULHSU)? mulhuhi"),
 ("REM uses unsigned operands",            "mul_div.v", "(oplatched==F3_REM)?rsigned:runsigned", "(oplatched==F3_REM)?runsigned:runsigned"),
 ("AMOMIN compares unsigned",              "amo_unit.v", "($signed(oldval) < $signed(rs2val))? oldval:rs2val", "(oldval < rs2val)? oldval:rs2val"),
 ("AMOMAXU picks the minimum",             "amo_unit.v", "F5_AMOMAXU: amo_compute = (oldval > rs2val)", "F5_AMOMAXU: amo_compute = (oldval < rs2val)"),
 ("fcsr write takes wrong frm bits",       "fcsr_unit.v", "frm_r <= newval[7:5];", "frm_r <= newval[6:4];"),
 ("round-up mode uses wrong sign",         "fp_pack_round.v", "`RM_RUP: round_up = (g | s) & ~sign;", "`RM_RUP: round_up = (g | s) & sign;"),
 ("FLT computed wrongly",                  "fp_compare.v", "lt = !mag_a_gt_b && !mag_a_eq_b;", "lt = mag_a_gt_b;"),
 ("unaligned fetch ignores next word",     "instruction_memory.v", "{w1[15:0], w0[31:16]}", "{16'b0, w0[31:16]}"),
 ("c.sub encoded as add",                  "rvc_decomp.v", "f_r(7'b0100000, rs2p, rs1p, 3'b000, rs1p, OP_REG)", "f_r(7'b0000000, rs2p, rs1p, 3'b000, rs1p, OP_REG)"),
 ("c.jal links x0",                        "rvc_decomp.v", "instr = f_j(imm_cj_se, X1);", "instr = f_j(imm_cj_se, X0);"),
 ("c.srai encoded as srli",                "rvc_decomp.v", "f_i({6'b010000, shamt6}", "f_i({6'b000000, shamt6}"),
 ("c.lui immediate zero-extended",         "rvc_decomp.v", "{{15{ci[12]}}, ci[6:2]}", "{15'b0, ci[12], ci[6:2]}"),
]
tmp = tempfile.mkdtemp()
survived = 0
for desc, f, old, new in M:
    d = os.path.join(tmp, "rtl"); shutil.rmtree(d, ignore_errors=True); shutil.copytree(os.path.join(ROOT, "rtl"), d)
    p = os.path.join(d, f); t = open(p).read()
    if old not in t: print(f"BAD MUTANT (pattern not found): {desc}"); survived += 1; continue
    open(p, "w").write(t.replace(old, new, 1))
    vvp = os.path.join(tmp, "m.vvp")
    srcs = sorted(os.path.join(d, x) for x in os.listdir(d) if x.endswith(".v"))
    c = subprocess.run(["iverilog", "-g2012", "-Wno-timescale", "-I", d, "-o", vvp, os.path.join(ROOT, "tb", "tb_riscv_core.v")] + srcs, capture_output=True, text=True)
    if c.returncode: print(f"COMPILE ERROR: {desc}\n{c.stderr}"); survived += 1; continue
    try:
        out = subprocess.run(["vvp", vvp, f"+DIR={os.path.join(ROOT, 'tests', 'core')}", "+MAXCYC=20000"], capture_output=True, text=True, timeout=120).stdout
    except subprocess.TimeoutExpired:
        out = "FAILED (timeout)"
    caught = [l.split()[1] for l in out.splitlines() if l.startswith("FAIL ") and not l.startswith("FAILED")]
    ok = "FAILED" in out
    print(("CAUGHT   " if ok else "SURVIVED ") + f"{desc}" + (f"   [{', '.join(caught)}]" if ok else ""))
    survived += 0 if ok else 1
shutil.rmtree(tmp, ignore_errors=True)
print(f"\n{len(M) - survived} of {len(M)} injected bugs caught")
sys.exit(1 if survived else 0)
