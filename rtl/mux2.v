module mux2#(
    parameter WIDTH = 32)
    (
    input  wire sel,
    input  wire [WIDTH-1:0] i0,
    input  wire [WIDTH-1:0] i1,
    output wire [WIDTH-1:0] out
);
assign out=sel? i1:i0;
endmodule
