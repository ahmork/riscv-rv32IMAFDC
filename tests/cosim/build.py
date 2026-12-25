#!/usr/bin/env python3
"""build.py <src.S|src.c> <outdir>  ->  outdir/prog.elf, text.hex (imem), data.hex (dmem), disasm.txt"""
import sys, os, subprocess, struct
src, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(out, exist_ok=True)
CC = "riscv64-unknown-elf-gcc"
march = os.environ.get("MARCH", "rv32imafdc")
cmd = [CC, f"-march={march}", "-mabi=ilp32d", "-O2" if src.endswith(".c") else "-O0", "-mno-relax", "-nostdlib", "-nostartfiles",
       "-ffreestanding", "-fno-builtin", "-fno-tree-loop-distribute-patterns", "-fno-pic", "-mcmodel=medany", "-static", "-T", f"{here}/link.ld",
       f"{here}/crt0.S", src, "-o", f"{out}/prog.elf", "-lgcc"]
subprocess.run(cmd, check=True)
dis = subprocess.run(["riscv64-unknown-elf-objdump", "-d", "-M", "no-aliases", f"{out}/prog.elf"], capture_output=True, text=True).stdout
open(f"{out}/disasm.txt", "w").write(dis)
# --- tiny ELF32 reader: split PT_LOAD segments into ROM (text) / RAM (data) images ---
d = open(f"{out}/prog.elf", "rb").read()
phoff, = struct.unpack_from("<I", d, 28); phentsize, phnum = struct.unpack_from("<HH", d, 42)
rom = bytearray(4096); ram = bytearray(4096); used_rom = used_ram = 0
for i in range(phnum):
    t, off, va, pa, fsz, msz, fl, al = struct.unpack_from("<IIIIIIII", d, phoff + i * phentsize)
    if t != 1 or fsz == 0: continue
    if 0x80000000 <= va < 0x80001000:
        rom[va-0x80000000: va-0x80000000+fsz] = d[off:off+fsz]; used_rom = max(used_rom, va-0x80000000+fsz)
    elif 0x80001000 <= va < 0x80002000:
        ram[va-0x80001000: va-0x80001000+fsz] = d[off:off+fsz]; used_ram = max(used_ram, va-0x80001000+fsz)
    else: sys.exit(f"segment at {va:#x} outside ROM/RAM")
def words(b): return [struct.unpack_from("<I", b, 4*i)[0] for i in range(1024)]
open(f"{out}/text.hex", "w").write("\n".join("%08x" % w for w in words(rom)) + "\n")
open(f"{out}/data.hex", "w").write("\n".join("%08x" % w for w in words(ram)) + "\n")
print(f"{src}: text {used_rom} bytes, data {used_ram} bytes")
