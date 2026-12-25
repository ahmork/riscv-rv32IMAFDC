// Instruction memory: 4 KB ROM mapped at ROM_BASE.
//
// Returns the 32 bits that start at address A (halfword aligned), so a 32-bit
// instruction may straddle a word boundary and a 16-bit compressed instruction
// may sit in either half of a word:
//   A[1] = 0 : RD = word at A
//   A[1] = 1 : RD = {low half of next word, high half of word at A}
// Fetches outside the ROM return 0 (decoded as a no-op).
// The image is loaded from the file given by +PROG=<file.hex>; without it the ROM is all zeros.
module instruction_memory #(
    parameter [31:0] ROM_BASE = 32'h0
)(
    input  wire [31:0] A,
    output wire [31:0] RD
);

reg [31:0]   mem [0:1023];
reg [1023:0] progfile;

integer m;
initial begin
    for (m = 0; m < 1024; m = m + 1) mem[m] = 32'b0;
    if ($value$plusargs("PROG=%s", progfile)) $readmemh(progfile, mem);
end

wire        in_rom = (A[31:12] == ROM_BASE[31:12]);
wire [9:0]  widx   = A[11:2];
wire        last   = (widx == 10'd1023);
wire [31:0] w0     = in_rom ? mem[widx] : 32'b0;
wire [31:0] w1     = (in_rom && !last) ? mem[widx + 10'd1] : 32'b0;

assign RD = A[1] ? {w1[15:0], w0[31:16]} : w0;

endmodule
