import struct

def r_type(funct7, rs2, rs1, funct3, rd, opcode):
    return (funct7<<25)|(rs2<<20)|(rs1<<15)|(funct3<<12)|(rd<<7)|opcode

def i_type(imm, rs1, funct3, rd, opcode):
    imm &= 0xFFF
    return (imm<<20)|(rs1<<15)|(funct3<<12)|(rd<<7)|opcode

def s_type(imm, rs2, rs1, funct3, opcode):
    imm &= 0xFFF
    imm11_5 = (imm>>5)&0x7F
    imm4_0 = imm&0x1F
    return (imm11_5<<25)|(rs2<<20)|(rs1<<15)|(funct3<<12)|(imm4_0<<7)|opcode

def b_type(imm, rs2, rs1, funct3, opcode):
    # imm is byte offset, must be even, 13-bit signed range
    imm &= 0x1FFF
    b12 = (imm>>12)&1
    b10_5 = (imm>>5)&0x3F
    b4_1 = (imm>>1)&0xF
    b11 = (imm>>11)&1
    return (b12<<31)|(b10_5<<25)|(rs2<<20)|(rs1<<15)|(funct3<<12)|(b4_1<<8)|(b11<<7)|opcode

def j_type(imm, rd, opcode):
    imm &= 0x1FFFFF
    b20 = (imm>>20)&1
    b10_1 = (imm>>1)&0x3FF
    b11 = (imm>>11)&1
    b19_12 = (imm>>12)&0xFF
    return (b20<<31)|(b10_1<<21)|(b11<<20)|(b19_12<<12)|rd<<7|opcode

# instruction helpers
def addi(rd,rs1,imm): return i_type(imm,rs1,0b000,rd,0b0010011)
def add(rd,rs1,rs2):  return r_type(0b0000000,rs2,rs1,0b000,rd,0b0110011)
def sub(rd,rs1,rs2):  return r_type(0b0100000,rs2,rs1,0b000,rd,0b0110011)
def sw(rs2,imm,rs1):  return s_type(imm,rs2,rs1,0b010,0b0100011)
def lw(rd,imm,rs1):   return i_type(imm,rs1,0b010,rd,0b0000011)
def beq(rs1,rs2,imm): return b_type(imm,rs2,rs1,0b000,0b1100011)
def jal(rd,imm):      return j_type(imm,rd,0b1101111)

# M-extension (funct7=0000001, opcode R-type 0110011)
def mul(rd,rs1,rs2):    return r_type(0b0000001,rs2,rs1,0b000,rd,0b0110011)
def mulh(rd,rs1,rs2):   return r_type(0b0000001,rs2,rs1,0b001,rd,0b0110011)
def mulhsu(rd,rs1,rs2): return r_type(0b0000001,rs2,rs1,0b010,rd,0b0110011)
def mulhu(rd,rs1,rs2):  return r_type(0b0000001,rs2,rs1,0b011,rd,0b0110011)
def div(rd,rs1,rs2):    return r_type(0b0000001,rs2,rs1,0b100,rd,0b0110011)
def divu(rd,rs1,rs2):   return r_type(0b0000001,rs2,rs1,0b101,rd,0b0110011)
def rem(rd,rs1,rs2):    return r_type(0b0000001,rs2,rs1,0b110,rd,0b0110011)
def remu(rd,rs1,rs2):   return r_type(0b0000001,rs2,rs1,0b111,rd,0b0110011)

# A-extension (opcode 0101111), funct3=010 for .w, funct7[6:2]=funct5, funct7[1:0]=aq/rl(0)
def amo(funct5,rd,rs1,rs2):
    funct7 = (funct5<<2) # aq=rl=0
    return r_type(funct7,rs2,rs1,0b010,rd,0b0101111)

def amoadd(rd,rs1,rs2):  return amo(0b00000,rd,rs1,rs2)
def amoswap(rd,rs1,rs2): return amo(0b00001,rd,rs1,rs2)
def lr(rd,rs1):          return amo(0b00010,rd,rs1,0)
def sc(rd,rs1,rs2):      return amo(0b00011,rd,rs1,rs2)

