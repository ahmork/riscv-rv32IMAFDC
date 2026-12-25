module amo_unit(
    input wire clk,rst_n, AtomicM,
    input wire [4:0] Funct5M,
    input wire [31:0] AddrM, WriteDataM, ReadDataM,

    output wire AtomicMemWriteM,
    output wire [31:0] AtomicWriteDataM, AtomicResultM
);

localparam F5_AMOADD= 5'b00000;
localparam F5_AMOSWAP= 5'b00001;
localparam F5_LR=5'b00010;
localparam F5_SC= 5'b00011;
localparam F5_AMOXOR= 5'b00100;
localparam F5_AMOOR= 5'b01000;
localparam F5_AMOAND= 5'b01100;
localparam F5_AMOMIN= 5'b10000;
localparam F5_AMOMAX= 5'b10100;
localparam F5_AMOMINU= 5'b11000;
localparam F5_AMOMAXU= 5'b11100;

wire is_lr= AtomicM && (Funct5M== F5_LR);
wire is_sc= AtomicM && (Funct5M== F5_SC);
wire is_amo= AtomicM && !is_lr && !is_sc;

// Single reservation: one valid bit and one address.

 reg reservation_valid;
 reg [31:0] reservation_addr;


 wire sc_success= is_sc && reservation_valid && (reservation_addr==AddrM);
// SC succeeds (writes memory, rd = 0) only with a valid reservation on the same address; otherwise rd = 1.

 always @(posedge clk)begin
    if(!rst_n)begin
        reservation_valid<=1'b0; 
        end
        else if(is_lr)begin
            reservation_valid<=1'b1;
            reservation_addr<=AddrM;
        end
        else if (is_sc)begin
            reservation_valid<=1'b0;
        end
        else if(is_amo && reservation_valid && (reservation_addr==AddrM))begin
            reservation_valid<=1'b0;
        end
 end


// New memory value for an AMO, from the old memory value and rs2.

function [31:0]amo_compute;
    input [4:0]op;
    input [31:0] oldval, rs2val;
    begin
        case(op)
        F5_AMOSWAP: amo_compute = rs2val;
        F5_AMOADD: amo_compute = oldval + rs2val;
        F5_AMOXOR: amo_compute = oldval ^ rs2val;
        F5_AMOAND: amo_compute = oldval & rs2val;
        F5_AMOOR: amo_compute = oldval | rs2val;
        F5_AMOMIN: amo_compute = ($signed(oldval) < $signed(rs2val))? oldval:rs2val;
        F5_AMOMAX: amo_compute = ($signed(oldval) > $signed(rs2val))? oldval:rs2val;
        F5_AMOMINU: amo_compute = (oldval < rs2val)? oldval : rs2val;
        F5_AMOMAXU: amo_compute = (oldval > rs2val)? oldval : rs2val;
        default: amo_compute = oldval;
    endcase
    end
endfunction

wire [31:0] amo_new_value= amo_compute(Funct5M, ReadDataM, WriteDataM);

assign AtomicMemWriteM= sc_success || is_amo;
assign AtomicWriteDataM= is_amo? amo_new_value: WriteDataM;

assign AtomicResultM= is_lr? ReadDataM: is_sc? {31'b0, ~sc_success}: ReadDataM;

endmodule
