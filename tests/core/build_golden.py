#!/usr/bin/env python3
"""Build every suite in tests/core/suites and record Spike's results as golden files.

For each suite <name>.S this writes golden/<name>/:
  text.hex    instruction ROM image          data.hex   initial data RAM image
  ram.hex     expected final data RAM        xregs.hex / fregs.hex  expected final registers
  groups.txt  result-block names, start word, word count (for readable failure reports)
Needs riscv64-unknown-elf-gcc/objdump/nm and spike in PATH. The generated files are committed, so
the testbench itself runs with only iverilog."""
import os, re, struct, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
COSIM = os.path.join(HERE, "..", "cosim")
SUITES = [l.strip() for l in open(os.path.join(HERE, "suites.txt")) if l.strip() and not l.startswith("#")]
GOLD = os.path.join(HERE, "golden")
RAM_BASE, RAM_WORDS, TOHOST_WORD = 0x80001000, 1024, 0x3C0

def run(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, text=True, **kw).stdout

def build(name):
    out = os.path.join(GOLD, name)
    os.makedirs(out, exist_ok=True)
    env = dict(os.environ, CPATH=HERE)                       # lets #include "common.inc" resolve
    subprocess.run([sys.executable, os.path.join(COSIM, "build.py"), os.path.join(HERE, "suites", name + ".S"), out],
                   check=True, capture_output=True, env=env)
    log = os.path.join(out, "spike.log")
    subprocess.run(["spike", "--isa=rv32imafdc", "-m0x80000000:0x10000", "--log-commits", f"--log={log}",
                    os.path.join(out, "prog.elf")], check=True, capture_output=True, timeout=120)
    return out

def replay(out):
    ram = bytearray(RAM_WORDS * 4)
    for i, w in enumerate(open(os.path.join(out, "data.hex")).read().split()):
        ram[4*i:4*i+4] = struct.pack("<I", int(w, 16))
    xr, fr = [0]*32, [0]*32
    rx = re.compile(r"core\s+\d+:\s+\d+\s+0x([0-9a-f]+)\s+\(0x([0-9a-f]+)\)(.*)$")
    n = 0
    for line in open(os.path.join(out, "spike.log")):
        m = rx.match(line)
        if not m or int(m.group(1), 16) < 0x80000000: continue
        n += 1
        for mm in re.finditer(r"\b([xf])(\d+)\s+0x([0-9a-f]+)", m.group(3)):
            k, r, v = mm.group(1), int(mm.group(2)), int(mm.group(3), 16)
            if k == "x":
                if r: xr[r] = v & 0xFFFFFFFF
            else: fr[r] = v
        for mm in re.finditer(r"\bmem\s+0x([0-9a-f]+)\s+0x([0-9a-f]+)", m.group(3)):
            a, v, nb = int(mm.group(1), 16), int(mm.group(2), 16), len(mm.group(2)) // 2
            if RAM_BASE <= a < RAM_BASE + RAM_WORDS*4:
                for k in range(nb): ram[a - RAM_BASE + k] = (v >> (8*k)) & 0xFF
    return ram, xr, fr, n

def groups(out):
    syms = []
    for l in run(["riscv64-unknown-elf-nm", "-S", "--size-sort", os.path.join(out, "prog.elf")]).splitlines():
        p = l.split()
        if len(p) == 4 and p[3].startswith("res_"):
            syms.append((int(p[0], 16), int(p[1], 16), p[3][4:]))
    return [(nm, (a - RAM_BASE)//4, sz//4) for a, sz, nm in sorted(syms)]

for name in SUITES:
    out = build(name)
    ram, xr, fr, n = replay(out)
    open(os.path.join(out, "ram.hex"), "w").write("\n".join("%08x" % struct.unpack_from("<I", ram, 4*i)[0] for i in range(RAM_WORDS)) + "\n")
    open(os.path.join(out, "xregs.hex"), "w").write("\n".join("%08x" % v for v in xr) + "\n")
    open(os.path.join(out, "fregs.hex"), "w").write("\n".join("%016x" % v for v in fr) + "\n")
    g = groups(out)
    open(os.path.join(out, "groups.txt"), "w").write("".join(f"{nm} {st} {ln}\n" for nm, st, ln in g))
    mn = set()                       # instructions actually encoded in the suite (everything after main)
    started = False
    for l in open(os.path.join(out, "disasm.txt")):
        if "<main>:" in l: started = True
        parts = l.split("\t")
        if started and len(parts) >= 3 and parts[2].strip():
            m = parts[2].split()[0]
            if m == "c.addi" and len(parts) > 3 and parts[3].strip() == "zero,0": m = "c.nop"
            mn.add(m)
    open(os.path.join(out, "mnemonics.txt"), "w").write("\n".join(sorted(mn)) + "\n")
    for junk in ("spike.log", "prog.elf", "disasm.txt"):
        os.remove(os.path.join(out, junk)) if os.path.exists(os.path.join(out, junk)) else None
    print(f"{name}: {n} instructions, {len(g)} result groups, {sum(l for _,_,l in g)} result words")
