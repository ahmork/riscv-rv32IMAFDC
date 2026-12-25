// Program counter register (PCF). Holds its value while StallF is asserted.
module pc_reg #(
    parameter [31:0] RESET_PC = 32'h0
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        StallF,
    input  wire [31:0] PCNextF,
    output reg  [31:0] PCF
);

always @(posedge clk) begin
    if (!rst_n)
        PCF <= RESET_PC;
    else if (!StallF)
        PCF <= PCNextF;
end

endmodule
