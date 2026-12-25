# Architecture and signal naming

![Pipeline diagram](pipeline_diagram.svg)

The core is a classic 5-stage pipeline (Fetch, Decode, Execute, Memory, Writeback) with a Hazard Unit.
The diagram above was drawn for this design (open the SVG to zoom). Signal names follow the convention of
Harris & Harris, *Digital Design and Computer Architecture: RISC-V Edition*: **`<Name><Stage>`**, where the stage suffix is `F`, `D`, `E`, `M` or `W`.
A signal keeps its name as it moves down the pipeline and only the suffix changes
(`RegWriteD` -> `RegWriteE` -> `RegWriteM` -> `RegWriteW`).

## Blocks

| Diagram block | Module | File |
|---|---|---|
| PC register | `pc_reg` | `rtl/pc_reg.v` |
| Instruction Memory | `instruction_memory` | `rtl/instruction_memory.v` |
| (C extension) | `rvc_decomp` | `rtl/rvc_decomp.v` |
| Control Unit | `control_unit` = `main_decoder` + `alu_decoder` | `rtl/control_unit.v` |
| Register File | `register_file` | `rtl/register_file.v` |
| Extend | `extend` | `rtl/extend.v` |
| ALU | `alu` | `rtl/alu.v` |
| Data Memory | `data_memory` | `rtl/data_memory.v` |
| Hazard Unit | `hazard_unit` | `rtl/hazard_unit.v` |
| IF/ID, ID/EX, EX/MEM, MEM/WB | `if_id_reg`, `id_ex_reg`, `ex_mem_reg`, `mem_wb_reg` | `rtl/` (one file each) |
| Top level | `riscv_core` | `rtl/riscv_core.v` |

Extensions are separate units attached to the same pipeline: `mul_div` (M), `amo_unit` (A),
`fpu_top` + `fp_register_file` and the `fp_*` arithmetic units (F/D), `fcsr_unit` (fflags/frm/fcsr CSRs).

## Signals

| Signal | Meaning |
|---|---|
| `PCF`, `PCNextF`, `PCPlus4F` | Current PC, next PC, sequential PC (PC+4, or PC+2 for a compressed instruction) |
| `InstrD` | Instruction in Decode (always 32 bits; compressed instructions are expanded in Fetch) |
| `Rs1D`, `Rs2D`, `RdD` | Register fields of `InstrD` (`Rs3D` is the third FMA source) |
| `RD1D`, `RD2D`, `ImmExtD` | Register file read data, extended immediate |
| `RD1E`, `RD2E`, `PCE`, `Rs1E`, `Rs2E`, `RdE`, `ImmExtE`, `PCPlus4E` | ID/EX register outputs |
| `SrcAE`, `SrcBE`, `WriteDataE` | ALU operands and store data after forwarding / ALUSrc |
| `ZeroE`, `PCSrcE`, `PCTargetE` | Branch/jump resolution in Execute |
| `ALUResultM`, `WriteDataM`, `RdM`, `PCPlus4M` | EX/MEM register outputs |
| `ReadDataW`, `ALUResultW`, `RdW`, `PCPlus4W`, `ResultW` | MEM/WB outputs and the value written back |
| `RegWrite`, `ResultSrc`, `MemWrite`, `Jump`, `Branch`, `ALUControl`, `ALUSrc`, `ImmSrc` | Control signals (stage suffix `D`, `E`, `M` or `W`) |
| `StallF`, `StallD`, `FlushD`, `FlushE`, `ForwardAE`, `ForwardBE` | Hazard Unit outputs |

Register file ports use the textbook names (`A1`, `A2`, `A3`, `WD3`, `WE3`, `RD1`, `RD2`),
as are the memory ports (`A`, `RD`, `WE`, `WD`).

## Differences from the textbook pipeline

| Item | Here | Why |
|---|---|---|
| `ImmSrcD` | 3 bits | Adds a U-type format (LUI/AUIPC) and a zero immediate (AMO address) |
| `ALUControlD` | 4 bits | Shifts and SLTU |
| `ALUResultE` | Mux of ALU, mul/div, CSR and FP-to-integer results | M, F/D and Zicsr instructions produce their result in Execute |
| `ALUResultFinalM` | `ALUResultM`, or the old memory value / SC flag for atomics | Forwarding and writeback of LR/SC/AMO results |
| `PCPlus4F` | PC+2 for a 16-bit instruction | C extension; it is also the JAL/JALR link value |
| `ALUSrcAD/E` | Selects rs1, PC or zero for ALU operand A | AUIPC and LUI |
| `JalrD/E` | JALR target comes from the ALU | `(rs1 + imm) & ~1` |

## Extension signals

| Prefix / name | Meaning |
|---|---|
| `MulDiv*`, `Atomic*`, `Funct3*`, `Funct5*`, `Funct7*` | M and A extension control, carried through the pipeline |
| `FRegWrite*`, `FMemWrite*`, `FFmt*` | FP register write, FP store, format (0 = single, 1 = double) |
| `FPValid*`, `IsFMA*`, `FPInt*` | Instruction goes to the FPU, is a fused multiply-add, or returns an integer result |
| `FUse1D`, `FUse2D`, `FUse3D` | Decode instruction reads `f[rs1]`, `f[rs2]`, `f[rs3]` |
| `FRD1D/E`, `FSrcAE`, `FForwardAE`, `FPResultM`, `FResultW` | FP data path (64 bits) and its forwarding |
| `CSRD`, `CSRE`, `CSRReadDataE`, `FFlagsW`, `FRM` | fflags/frm/fcsr access |

## Constants

Opcodes, ALU control codes, immediate formats, `ResultSrc` and forwarding select values are named in
`rtl/riscv_defs.vh` (for example `` `OP_BRANCH ``, `` `ALU_SUB ``, `` `IMM_J ``, `` `FWD_M ``).
FPU constants (rounding modes, flag bits, unpacked-float layout) are in `rtl/fp_defs.vh`.
