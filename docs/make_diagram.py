# Generates docs/pipeline_diagram.svg (original drawing of this core). Run: python3 docs/make_diagram.py
out = []
def add(s): out.append(s)
FONT = "Helvetica, Arial, sans-serif"
INK, MUTE = "#1f2933", "#5f6b7a"
def rect(x, y, w, h, fill="#ffffff", stroke=INK, rx=5, sw=1.4, dash=None):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{d}/>')
def text(x, y, s, size=12, anchor="middle", weight="normal", fill=INK, italic=False):
    st = ' font-style="italic"' if italic else ""
    s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    add(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}" font-weight="{weight}" fill="{fill}"{st}>{s}</text>')
def lines(x, y, ls, size=12, gap=15, anchor="middle", fill=INK, weight="normal"):
    for i, l in enumerate(ls):
        text(x, y + i*gap, l, size, anchor, weight if i == 0 else "normal", fill)
def arrow(pts, color=INK, dash=None, sw=1.6, head=True):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    m = ' marker-end="url(#ah)"' if head and not dash else (' marker-end="url(#ahd)"' if head else "")
    add(f'<polyline points="{" ".join(f"{a},{b}" for a,b in pts)}" fill="none" stroke="{color}" stroke-width="{sw}"{d}{m}/>')
def dot(x, y): add(f'<circle cx="{x}" cy="{y}" r="3" fill="{INK}"/>')
def block(x, y, w, h, title, sub=(), fill="#ffffff", stroke=INK, tsize=13, ssize=10.5):
    rect(x, y, w, h, fill, stroke)
    cy = y + 18
    text(x + w/2, cy, title, tsize, weight="bold")
    for i, s in enumerate(sub): text(x + w/2, cy + 15 + i*13, s, ssize, fill=MUTE)

W, H = 1500, 850
add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" font-family="{FONT}">')
add('<defs><marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#1f2933"/></marker>'
    '<marker id="ahd" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#c2410c"/></marker></defs>')
rect(0, 0, W, H, "#ffffff", "none", 0, 0)
text(20, 24, "RV32IMAFDC 5-stage pipeline (riscv_core)", 17, "start", "bold")
text(W-20, 24, "Signal names: <Name><Stage>, stage suffix F D E M W", 12, "end", fill=MUTE)

# stage backgrounds
stages = [("Fetch", 20, 330, "#eef5ff"), ("Decode", 362, 288, "#f2f9ee"), ("Execute", 682, 408, "#fff8ec"),
          ("Memory", 1122, 218, "#f6f0fb"), ("Writeback", 1372, 116, "#eef9f8")]
for n, x, w, c in stages:
    rect(x, 80, w, 570, c, "#c9d3df", 8, 1)
    text(x + 10, 100, n, 14, "start", "bold", MUTE)
# pipeline registers
BARS = {"IF/ID": 338, "ID/EX": 658, "EX/MEM": 1098, "MEM/WB": 1348}
for n, x in BARS.items():
    rect(x, 110, 16, 380, "#52606d", "#1f2933", 3)
    text(x + 8, 106, n, 12, weight="bold")

# ---------------------------------------------------------------- Fetch
rect(30, 215, 44, 80, "#ffffff"); text(52, 258, "PC", 11, weight="bold"); text(52, 271, "mux", 11, weight="bold")
text(40, 236, "1", 10, fill=MUTE); text(40, 283, "0", 10, fill=MUTE)
block(104, 232, 56, 46, "PC", (), tsize=13)
arrow([(74, 255), (104, 255)]); text(89, 247, "PCNextF", 9, fill=MUTE)
arrow([(160, 255), (178, 255)]); dot(178, 255); text(168, 270, "PCF", 10, fill=MUTE)
block(190, 105, 120, 56, "Instruction", ("Memory",)); text(250, 133, "", 1)
arrow([(178, 255), (178, 133), (190, 133)]); text(184, 129, "A", 9, "end", fill=MUTE)
block(190, 190, 120, 46, "RVC", ("decompressor",), "#e6f6f4", "#0f766e")
arrow([(250, 161), (250, 190)]); text(256, 180, "FetchWindowF", 9, "start", fill=MUTE)
rect(226, 270, 48, 38, "#ffffff"); text(250, 293, "mux", 11, weight="bold")
arrow([(250, 236), (250, 270)])
arrow([(310, 133), (322, 133), (322, 289), (274, 289)])
text(256, 322, "sel:", 9, "start", fill=MUTE); text(256, 332, "IsCompressedF", 9, "start", fill=MUTE)
arrow([(250, 308), (250, 350), (338, 350)]); text(300, 344, "InstrF", 10, fill=MUTE)
block(104, 380, 108, 38, "PC + 2 / 4", ())
arrow([(178, 255), (178, 380)])
arrow([(158, 418), (158, 440), (338, 440)]); text(250, 434, "PCPlus4F", 10, fill=MUTE); dot(158, 440)
arrow([(158, 440), (14, 440), (14, 283), (30, 283)])
# PCTargetE / PCSrcE return paths from Execute
arrow([(860, 110), (860, 48), (8, 48), (8, 236), (30, 236)], sw=1.6)
text(430, 43, "PCTargetE (from Execute)", 10, fill=MUTE)
arrow([(800, 110), (800, 62), (52, 62), (52, 215)], sw=1.6)
text(430, 57, "PCSrcE (from Execute)", 10, fill=MUTE, italic=False)
text(30, 470, "PCF and PCPlus4F also pass into IF/ID", 9.5, "start", fill=MUTE)

# ---------------------------------------------------------------- Decode
arrow([(354, 350), (372, 350)]); dot(372, 350); text(376, 282, "InstrD", 10, "start", fill=MUTE)
add(f'<line x1="372" y1="144" x2="372" y2="350" stroke="{INK}" stroke-width="1.6"/>')
rect(385, 100, 250, 92, "#ffffff")
text(510, 118, "Control Unit", 13, weight="bold")
lines(510, 133, ["main decoder + ALU decoder", "in: op, funct3, funct7",
                  "RegWriteD ResultSrcD MemWriteD JumpD BranchD", "ALUControlD ALUSrcD ImmSrcD + M / A / FP controls"], 10, 14, fill=MUTE)
arrow([(372, 144), (385, 144)])
arrow([(635, 144), (658, 144)])
arrow([(442, 192), (442, 206)], "#c2410c", dash="4 3"); text(450, 202, "ImmSrcD", 9, "start", fill=MUTE)
block(385, 206, 115, 40, "Extend", ())
arrow([(372, 226), (385, 226)]); dot(372, 226)
arrow([(500, 226), (658, 226)]); text(580, 220, "ImmExtD", 10, fill=MUTE)
block(385, 290, 125, 100, "Register File", ("A1 A2  (Rs1D Rs2D)", "A3 WD3 WE3 (write)", "x0 - x31, 32-bit"))
arrow([(372, 330), (385, 330)]); dot(372, 330)
block(525, 290, 115, 100, "FP Register File", ("f0 - f31, 64-bit", "Rs1D Rs2D Rs3D", "out: FRD1D FRD2D", "FRD3D"), "#e8f6ec", "#15803d")
arrow([(420, 290), (420, 258), (658, 258)]); text(600, 254, "RD1D", 10, fill=MUTE)
arrow([(475, 290), (475, 272), (658, 272)]); text(600, 284, "RD2D", 10, fill=MUTE)
for yy in (310, 335, 360): arrow([(640, yy), (658, yy)], "#15803d")
text(372, 575, "Also passed on: PCD, PCPlus4D, Rs1D, Rs2D, Rs3D, RdD,", 9.5, "start", fill=MUTE)
text(372, 588, "Funct3D, Funct5D, Funct7D", 9.5, "start", fill=MUTE)
text(558, 280, "", 1)
text(340, 625, "StallD, FlushD", 9.5, "end", fill="#c2410c")

# ---------------------------------------------------------------- Execute
block(760, 110, 140, 48, "Branch unit", ("PC + ImmExt, compare", "(Funct3E)"), tsize=12.5, ssize=10)
arrow([(674, 128), (760, 128)]); text(716, 122, "PCE, ImmExtE", 8.5, fill=MUTE)
block(690, 170, 96, 300, "Forwarding", ("muxes", "", "integer A, B:", "SrcAE", "WriteDataE", "", "FP A, B, C:", "FSrcAE FSrcBE", "FSrcCE", "", "sources: ID/EX,", "Memory, Writeback"), tsize=12.5, ssize=10)
for yy in (205, 240, 330, 360, 390): arrow([(674, yy), (690, yy)])
add(f'<line x1="800" y1="200" x2="800" y2="410" stroke="{INK}" stroke-width="1.6"/>')
arrow([(786, 200), (800, 200)]); text(806, 190, "", 1)
block(830, 170, 100, 64, "ALU", ("A: rs1 / PC / 0", "B: reg / imm"), tsize=13)
arrow([(800, 195), (830, 195)]); dot(800, 195); arrow([(800, 195), (800, 158)])
block(830, 248, 100, 46, "Mul / Div", ("M extension",), "#f3e8fb", "#7e22ce")
arrow([(800, 270), (830, 270)]); dot(800, 270)
block(830, 308, 100, 46, "CSR unit", ("fflags / frm",), "#e6f6f4", "#0f766e")
arrow([(800, 330), (830, 330)]); dot(800, 330)
block(830, 400, 150, 80, "FPU (F / D)", ("add sub mul fma", "div sqrt cvt", "cmp sgnj class"), "#e8f6ec", "#15803d")
arrow([(800, 415), (830, 415)]); dot(800, 415)
arrow([(786, 440), (830, 440)], "#15803d")
rect(985, 170, 58, 190, "#ffffff")
lines(1014, 220, ["Result", "mux", "", "ALU", "MulDiv", "CSR", "FP to int"], 10.5, 15)
arrow([(930, 200), (985, 200)]); arrow([(930, 271), (985, 271)]); arrow([(930, 331), (985, 331)])
arrow([(980, 430), (1014, 430), (1014, 360)], "#15803d"); text(1020, 424, "FPIntResultE", 8.5, "start", fill=MUTE)
arrow([(1043, 265), (1098, 265)]); text(1046, 259, "ALUResultE", 8, "start", fill=MUTE)
arrow([(980, 465), (1098, 465)], "#15803d"); text(1090, 459, "FPResultE (64-bit)", 9, "end", fill=MUTE)
arrow([(800, 372), (1098, 372)]); text(1090, 366, "WriteDataE", 9.5, "end", fill=MUTE)
text(690, 575, "Also passed on: RdE, PCPlus4E, Funct3E, Funct5E, FFmtE, FFlagsE,", 9.5, "start", fill=MUTE)
text(690, 588, "FSrcBE (FP store data), RegWriteE, ResultSrcE, MemWriteE, AtomicE, FP controls", 9.5, "start", fill=MUTE)
text(660, 625, "FlushE, StallE", 9.5, "end", fill="#c2410c")

# ---------------------------------------------------------------- Memory
block(1172, 150, 150, 90, "Data Memory", ("A  WD  WE  RD (32-bit)", "WD64  RD64 (FLD / FSD)"), tsize=13)
arrow([(1114, 180), (1172, 180)]); text(1120, 174, "ALUResultM", 9, "start", fill=MUTE)
block(1172, 270, 150, 56, "AMO unit", ("LR / SC / AMO", "read-modify-write"), "#f3e8fb", "#7e22ce")
arrow([(1114, 298), (1172, 298)]); text(1120, 292, "WriteDataM", 9, "start", fill=MUTE)
arrow([(1247, 240), (1247, 270)], head=True); arrow([(1247, 270), (1247, 240)], head=False)
block(1172, 345, 150, 46, "Load / store align", ("LB LH LBU LHU, SB SH",), tsize=12.5, ssize=10)
arrow([(1247, 326), (1247, 345)])
arrow([(1322, 368), (1348, 368)])
arrow([(1114, 420), (1348, 420)]); text(1231, 414, "ALUResultFinalM  (ALU or atomic result)", 9.5, fill=MUTE)
block(1172, 440, 150, 46, "FP result select", ("FLW/FLD data or FPU",), "#e8f6ec", "#15803d", tsize=12.5, ssize=10)
arrow([(1114, 465), (1172, 465)], "#15803d"); arrow([(1322, 465), (1348, 465)], "#15803d")
text(1130, 575, "To MEM/WB also: LoadDataM, FResultM, RdM,", 9.5, "start", fill=MUTE)
text(1130, 588, "PCPlus4M, RegWriteM, ResultSrcM, FFlagsM", 9.5, "start", fill=MUTE)
text(1100, 625, "StallE (bubble)", 9.5, "end", fill="#c2410c")

# ---------------------------------------------------------------- Writeback
rect(1392, 190, 62, 120, "#ffffff")
lines(1423, 222, ["Result", "mux", "ResultSrcW", "", "00 ALU", "01 Mem", "10 PC+4"], 9.5, 13)
for yy in (225, 255, 285): arrow([(1364, yy), (1392, yy)])
arrow([(1454, 255), (1478, 255), (1478, 510), (450, 510), (450, 390)]); text(1124, 504, "ResultW, RdW, RegWriteW  (to Register File)", 10.5, "start", fill=MUTE)
arrow([(1364, 465), (1440, 465), (1440, 535), (582, 535), (582, 390)], "#15803d"); text(1124, 551, "FResultW, RdW, FRegWriteW  (to FP Register File)", 10.5, "start", fill=MUTE)
text(1380, 575, "Also: RdW", 9.5, "start", fill=MUTE)
text(1380, 588, "FFlagsW to CSR unit", 9.5, "start", fill=MUTE)

# ---------------------------------------------------------------- Hazard unit
rect(300, 690, 820, 74, "#fff1e6", "#c2410c", 6, 1.6)
text(710, 712, "Hazard Unit", 14, weight="bold", fill="#9a3412")
text(710, 730, "inputs: Rs1D Rs2D Rs3D  Rs1E Rs2E Rs3E  RdE RdM RdW  RegWriteM/W  FRegWriteE/M/W  PCSrcE  MulDivBusyE  FPBusyE", 10.5, fill=MUTE)
text(710, 746, "outputs: ForwardAE/BE  FForwardAE/BE/CE  StallF StallD StallE  FlushD FlushE", 10.5, fill=MUTE)
for x in (346, 666, 1106): arrow([(x, 690), (x, 490)], "#c2410c", dash="5 4")
arrow([(738, 690), (738, 470)], "#c2410c", dash="5 4"); text(746, 640, "ForwardAE/BE, FForwardAE/BE/CE", 9.5, "start", fill="#c2410c")
arrow([(300, 727), (90, 727), (90, 300), (120, 300), (120, 278)], "#c2410c", dash="5 4"); text(98, 720, "StallF", 9.5, "start", fill="#c2410c")

# ---------------------------------------------------------------- legend
ly = 800
items = [("#ffffff", INK, "base RV32I datapath"), ("#f3e8fb", "#7e22ce", "M / A units"), ("#e8f6ec", "#15803d", "F / D floating point"),
         ("#e6f6f4", "#0f766e", "C decompressor, CSRs"), ("#fff1e6", "#c2410c", "hazard control (dashed)")]
x = 60
for f, s, l in items:
    rect(x, ly - 11, 22, 16, f, s, 3, 1.4); text(x + 30, ly + 2, l, 12, "start"); x += 30 + 8*len(l) + 24
add('</svg>')
open(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "pipeline_diagram.svg"), "w").write("\n".join(out))
