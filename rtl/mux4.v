module mux4#(
    parameter WIDTH = 32)
    (
    input  wire [1:0] sel,
    input  wire [WIDTH-1:0] i0,
    input  wire [WIDTH-1:0] i1,
    input  wire [WIDTH-1:0] i2,
    input  wire [WIDTH-1:0] i3,
    output wire [WIDTH-1:0] out
);
assign out= (sel == 2'b00)? i0: (sel== 2'b01)? i1: (sel==2'b10)? i2: i3;
endmodule
