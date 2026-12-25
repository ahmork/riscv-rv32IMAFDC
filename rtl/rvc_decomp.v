// =============================================================================
// rvc_decomp.v  --  RV32C ("compressed") instruction EXPANDER.   Pure combinational.
//
// Input : ci[15:0]  a 16-bit compressed instruction (ci[1:0] != 2'b11)
// Output: instr     the equivalent 32-bit RV32 instruction (what the compiler would have
//                   emitted without C). The rest of the pipeline never sees a 16-bit
//                   instruction: it only ever receives this 32-bit expansion.
//         illegal   1 when ci is a reserved / illegal encoding (all-zero halfword,
//                   c.addi4spn with imm 0, c.lwsp with rd=x0, ...). instr is forced
//                   to 32'b0 in that case; 32'b0 is decoded as a harmless no-op by
//                   main_decoder.v (there is no trap logic in this core).
//
// Covers RV32C = Zca (c.lw c.sw c.lwsp c.swsp c.j c.jal c.jr c.jalr c.beqz c.bnez c.li c.lui
//   c.addi c.addi16sp c.addi4spn c.slli c.srli c.srai c.andi c.mv c.add c.and c.or c.xor
//   c.sub c.nop c.ebreak) + Zcf (c.flw c.fsw c.flwsp c.fswsp) + Zcd (c.fld c.fsd c.fldsp c.fsdsp)
//
// Field naming:  rdp / rs1p / rs2p = the 3-bit "prime" register fields, which only reach
//                x8..x15 (and f8..f15), so the real register number is {2'b01, field}.
// =============================================================================
module rvc_decomp(
    input  wire [15:0] ci,
    output reg  [31:0] instr,
    output reg         illegal
);

// ---- opcode fields of the 16-bit word ----
wire [1:0] quad   = ci[1:0];            // quadrant: 00, 01, 10  (11 = not compressed)
wire [2:0] funct3 = ci[15:13];

// ---- register fields ----
wire [4:0] rd_rs1  = ci[11:7];          // full 5-bit rd / rs1   (CI, CR formats)
wire [4:0] rs2f    = ci[6:2];           // full 5-bit rs2        (CR, CSS formats)
wire [4:0] rs1p    = {2'b01, ci[9:7]};  // rs1' / rd' (CL, CS, CB, CA formats)
wire [4:0] rs2p    = {2'b01, ci[4:2]};  // rs2' / rd' (CL: rd', CS: rs2', CA: rs2')
wire [4:0] X0 = 5'd0, X1 = 5'd1, X2 = 5'd2;

// ---- immediates (every one is a re-ordering of bits, see the RISC-V spec tables) ----
// c.addi4spn : nzuimm[9:2]   = ci[10:7], ci[12:11], ci[5], ci[6]
wire [9:0]  imm_addi4spn = {ci[10:7], ci[12:11], ci[5], ci[6], 2'b00};
// c.lw / c.flw / c.sw / c.fsw : uimm[6:2] = ci[5], ci[12:10], ci[6]
wire [6:0]  imm_lw       = {ci[5], ci[12:10], ci[6], 2'b00};
// c.fld / c.fsd : uimm[7:3] = ci[6:5], ci[12:10]
wire [7:0]  imm_ld       = {ci[6:5], ci[12:10], 3'b000};
// CI-format 6-bit signed immediate (c.addi, c.li, c.andi) and shamt (c.slli/srli/srai)
wire [11:0] imm_ci       = {{7{ci[12]}}, ci[6:2]};          // sign-extended to 12 bits
wire [5:0]  shamt6       = {ci[12], ci[6:2]};               // ci[12] must be 0 on RV32
// c.addi16sp : nzimm[9:4] = ci[12], ci[4:3], ci[5], ci[2], ci[6]
wire [9:0]  imm_addi16sp = {ci[12], ci[4:3], ci[5], ci[2], ci[6], 4'b0000};
wire [11:0] imm_16sp_se  = {{2{ci[12]}}, imm_addi16sp};      // sign-extend 10 -> 12
// c.lui : nzimm[17:12] = ci[12], ci[6:2]  -> placed in bits [31:12], sign-extended
wire [19:0] imm_lui      = {{15{ci[12]}}, ci[6:2]};
// c.lwsp / c.flwsp : uimm[7:2] = ci[3:2], ci[12], ci[6:4]
wire [7:0]  imm_lwsp     = {ci[3:2], ci[12], ci[6:4], 2'b00};
// c.fldsp : uimm[8:3] = ci[4:2], ci[12], ci[6:5]
wire [8:0]  imm_ldsp     = {ci[4:2], ci[12], ci[6:5], 3'b000};
// c.swsp / c.fswsp : uimm[7:2] = ci[8:7], ci[12:9]
wire [7:0]  imm_swsp     = {ci[8:7], ci[12:9], 2'b00};
// c.fsdsp : uimm[8:3] = ci[9:7], ci[12:10]
wire [8:0]  imm_sdsp     = {ci[9:7], ci[12:10], 3'b000};
// c.j / c.jal : offset[11:1] = ci[12], ci[8], ci[10:9], ci[6], ci[7], ci[2], ci[11], ci[5:3]
wire [11:0] imm_cj       = {ci[12], ci[8], ci[10:9], ci[6], ci[7], ci[2], ci[11], ci[5:3], 1'b0};
wire [20:0] imm_cj_se    = {{9{imm_cj[11]}}, imm_cj};
// c.beqz / c.bnez : offset[8:1] = ci[12], ci[6:5], ci[2], ci[11:10], ci[4:3]
wire [8:0]  imm_cb       = {ci[12], ci[6:5], ci[2], ci[11:10], ci[4:3], 1'b0};
wire [12:0] imm_cb_se    = {{4{imm_cb[8]}}, imm_cb};

// ---- 32-bit instruction builders (same layouts as asm/asm.py) ----
function [31:0] f_i;  input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
    f_i = {imm, rs1, f3, rd, op};
endfunction
function [31:0] f_s;  input [11:0] imm; input [4:0] rs2; input [4:0] rs1; input [2:0] f3; input [6:0] op;
    f_s = {imm[11:5], rs2, rs1, f3, imm[4:0], op};
endfunction
function [31:0] f_r;  input [6:0] f7; input [4:0] rs2; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
    f_r = {f7, rs2, rs1, f3, rd, op};
endfunction
function [31:0] f_b;  input [12:0] imm; input [4:0] rs2; input [4:0] rs1; input [2:0] f3;
    f_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
endfunction
function [31:0] f_j;  input [20:0] imm; input [4:0] rd;
    f_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'b1101111};
endfunction

localparam OP_IMM = 7'b0010011, OP_REG = 7'b0110011, OP_LOAD = 7'b0000011, OP_STORE = 7'b0100011,
           OP_FLW = 7'b0000111, OP_FSW = 7'b0100111, OP_LUI = 7'b0110111, OP_JALR = 7'b1100111;

always @(*) begin
    instr   = 32'b0;
    illegal = 1'b0;
    case (quad)
    // ------------------------------------------------------------------ quadrant 0
    2'b00: case (funct3)
        3'b000: begin                                   // c.addi4spn  -> addi rd', x2, nzuimm
            instr = f_i({2'b00, imm_addi4spn}, X2, 3'b000, rs2p, OP_IMM);
            if (imm_addi4spn == 10'b0) illegal = 1'b1;  // also catches the all-zero halfword
        end
        3'b001: instr = f_i({4'b0, imm_ld},  rs1p, 3'b011, rs2p, OP_FLW);          // c.fld  -> fld rd', imm(rs1')
        3'b010: instr = f_i({5'b0, imm_lw},  rs1p, 3'b010, rs2p, OP_LOAD);         // c.lw   -> lw  rd', imm(rs1')
        3'b011: instr = f_i({5'b0, imm_lw},  rs1p, 3'b010, rs2p, OP_FLW);          // c.flw  -> flw rd', imm(rs1')  (RV32)
        3'b101: instr = f_s({4'b0, imm_ld},  rs2p, rs1p, 3'b011, OP_FSW);          // c.fsd  -> fsd rs2', imm(rs1')
        3'b110: instr = f_s({5'b0, imm_lw},  rs2p, rs1p, 3'b010, OP_STORE);        // c.sw   -> sw  rs2', imm(rs1')
        3'b111: instr = f_s({5'b0, imm_lw},  rs2p, rs1p, 3'b010, OP_FSW);          // c.fsw  -> fsw rs2', imm(rs1')  (RV32)
        default: illegal = 1'b1;                        // 100 is reserved
    endcase
    // ------------------------------------------------------------------ quadrant 1
    2'b01: case (funct3)
        3'b000: instr = f_i(imm_ci, rd_rs1, 3'b000, rd_rs1, OP_IMM);               // c.addi / c.nop -> addi rd, rd, imm
        3'b001: instr = f_j(imm_cj_se, X1);                                         // c.jal  -> jal x1, offset   (RV32 only)
        3'b010: instr = f_i(imm_ci, X0, 3'b000, rd_rs1, OP_IMM);                   // c.li   -> addi rd, x0, imm
        3'b011: begin
            if (rd_rs1 == X2) begin                                                 // c.addi16sp -> addi x2, x2, nzimm
                instr = f_i(imm_16sp_se, X2, 3'b000, X2, OP_IMM);
                if (imm_addi16sp == 10'b0) illegal = 1'b1;
            end else begin                                                          // c.lui -> lui rd, nzimm
                instr = {imm_lui, rd_rs1, OP_LUI};
                if (imm_lui == 20'b0) illegal = 1'b1;
            end
        end
        3'b100: case (ci[11:10])
            2'b00: begin                                                            // c.srli -> srli rd', rd', shamt
                instr = f_i({6'b000000, shamt6}, rs1p, 3'b101, rs1p, OP_IMM);
                if (ci[12]) illegal = 1'b1;                                         // shamt[5]=1 is reserved on RV32
            end
            2'b01: begin                                                            // c.srai -> srai rd', rd', shamt
                instr = f_i({6'b010000, shamt6}, rs1p, 3'b101, rs1p, OP_IMM);
                if (ci[12]) illegal = 1'b1;
            end
            2'b10: instr = f_i(imm_ci, rs1p, 3'b111, rs1p, OP_IMM);                 // c.andi -> andi rd', rd', imm
            2'b11: begin
                if (ci[12]) illegal = 1'b1;                                         // c.subw/c.addw are RV64 only
                else case (ci[6:5])
                    2'b00: instr = f_r(7'b0100000, rs2p, rs1p, 3'b000, rs1p, OP_REG); // c.sub -> sub
                    2'b01: instr = f_r(7'b0000000, rs2p, rs1p, 3'b100, rs1p, OP_REG); // c.xor -> xor
                    2'b10: instr = f_r(7'b0000000, rs2p, rs1p, 3'b110, rs1p, OP_REG); // c.or  -> or
                    2'b11: instr = f_r(7'b0000000, rs2p, rs1p, 3'b111, rs1p, OP_REG); // c.and -> and
                endcase
            end
        endcase
        3'b101: instr = f_j(imm_cj_se, X0);                                         // c.j     -> jal x0, offset
        3'b110: instr = f_b(imm_cb_se, X0, rs1p, 3'b000);                           // c.beqz  -> beq rs1', x0, offset
        3'b111: instr = f_b(imm_cb_se, X0, rs1p, 3'b001);                           // c.bnez  -> bne rs1', x0, offset
    endcase
    // ------------------------------------------------------------------ quadrant 2
    2'b10: case (funct3)
        3'b000: begin                                                               // c.slli -> slli rd, rd, shamt
            instr = f_i({6'b000000, shamt6}, rd_rs1, 3'b001, rd_rs1, OP_IMM);
            if (ci[12]) illegal = 1'b1;
        end
        3'b001: instr = f_i({3'b0, imm_ldsp}, X2, 3'b011, rd_rs1, OP_FLW);          // c.fldsp -> fld rd, imm(x2)
        3'b010: begin                                                               // c.lwsp  -> lw rd, imm(x2)
            instr = f_i({4'b0, imm_lwsp}, X2, 3'b010, rd_rs1, OP_LOAD);
            if (rd_rs1 == X0) illegal = 1'b1;
        end
        3'b011: instr = f_i({4'b0, imm_lwsp}, X2, 3'b010, rd_rs1, OP_FLW);          // c.flwsp -> flw rd, imm(x2)  (RV32)
        3'b100: begin
            if (!ci[12]) begin
                if (rs2f == X0) begin                                               // c.jr   -> jalr x0, 0(rs1)
                    instr = f_i(12'b0, rd_rs1, 3'b000, X0, OP_JALR);
                    if (rd_rs1 == X0) illegal = 1'b1;
                end else                                                            // c.mv   -> add rd, x0, rs2
                    instr = f_r(7'b0000000, rs2f, X0, 3'b000, rd_rs1, OP_REG);
            end else begin
                if (rs2f == X0) begin
                    if (rd_rs1 == X0) instr = 32'h00100073;                         // c.ebreak -> ebreak
                    else instr = f_i(12'b0, rd_rs1, 3'b000, X1, OP_JALR);           // c.jalr -> jalr x1, 0(rs1)
                end else                                                            // c.add  -> add rd, rd, rs2
                    instr = f_r(7'b0000000, rs2f, rd_rs1, 3'b000, rd_rs1, OP_REG);
            end
        end
        3'b101: instr = f_s({3'b0, imm_sdsp}, rs2f, X2, 3'b011, OP_FSW);            // c.fsdsp -> fsd rs2, imm(x2)
        3'b110: instr = f_s({4'b0, imm_swsp}, rs2f, X2, 3'b010, OP_STORE);          // c.swsp  -> sw  rs2, imm(x2)
        3'b111: instr = f_s({4'b0, imm_swsp}, rs2f, X2, 3'b010, OP_FSW);            // c.fswsp -> fsw rs2, imm(x2)
    endcase
    default: illegal = 1'b1;     // quad==11 is a 32-bit instruction, never sent here
    endcase
    if (illegal) instr = 32'b0;
end
endmodule
