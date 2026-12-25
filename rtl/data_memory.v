// Data memory: 4 KB word-addressed RAM (address bits [11:2], wraps).
// Port WE/WD/RD  : 32-bit word access.
// Port WE64/WD64/RD64 : 64-bit access (FLD/FSD) as two consecutive words,
//                       little-endian (low word at the lower address).
// Initial contents can be loaded with +DATA=<file.hex>.
module data_memory (
    input  wire        clk,
    input  wire        WE,
    input  wire [31:0] A,
    input  wire [31:0] WD,
    output wire [31:0] RD,
    input  wire        WE64,
    input  wire [63:0] WD64,
    output wire [63:0] RD64
);

reg [31:0]   mem [0:1023];
reg [1023:0] datafile;

integer k;
initial begin
    for (k = 0; k < 1024; k = k + 1)
        mem[k] = 32'b0;
    if ($value$plusargs("DATA=%s", datafile)) $readmemh(datafile, mem);
end

wire [9:0] idx  = A[11:2];
wire [9:0] idx1 = idx + 10'd1;

always @(posedge clk) begin
    if (WE)
        mem[idx] <= WD;
    else if (WE64) begin
        mem[idx]  <= WD64[31:0];
        mem[idx1] <= WD64[63:32];
    end
end

assign RD   = mem[idx];
assign RD64 = {mem[idx1], mem[idx]};

endmodule
