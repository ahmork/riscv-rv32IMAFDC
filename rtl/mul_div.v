module mul_div(
    input wire clk,rst_n,MulDivE,
    input wire [2:0] funct3,
    input wire [31:0] a,
    input wire [31:0] b,

    output wire [31:0] result,
    output wire busy,done
);

//   funct3[2] == 0  ->  one of the 4 MUL variants (combinational)
//   funct3[2] == 1  ->  one of the 4 DIV/REM variants (multi-cycle)
localparam F3_MUL = 3'b000;
localparam F3_MULH = 3'b001;
localparam F3_MULHSU = 3'b010;
localparam F3_MULHU = 3'b011;
localparam F3_DIV = 3'b100;
localparam F3_DIVU = 3'b101;
localparam F3_REM = 3'b110;
localparam F3_REMU = 3'b111;

wire mulop= MulDivE & ~funct3[2];
wire divop= MulDivE & funct3[2];

// ---- Multiply (combinational) ----
// Operands are extended to 33 bits (signed or zero) so one signed multiplier covers MUL/MULH/MULHSU/MULHU.

wire [32:0] aextu = {1'b0 ,a};
wire [32:0] aexts = {a[31],a};
wire [32:0] bextu = {1'b0 ,b};
wire [32:0] bexts = {b[31], b};

wire signed [65:0] produu= $signed(aextu)* $signed(bextu);
wire signed [65:0] prodss= $signed(aexts)* $signed(bexts);
wire signed [65:0] prodsu= $signed(aexts)* $signed(bextu);

// The low 32 bits of the product are identical for signed and unsigned operands.
wire [31:0]mullow= a*b ; 
wire [31:0]mulhhi= prodss[63:32] ;
wire [31:0]mulhsuhi= prodsu[63:32] ;
wire [31:0]mulhuhi= produu[63:32] ;

wire [31:0] mulresult= (funct3==F3_MUL)? mullow: 
                        (funct3==F3_MULH)? mulhhi: 
                        (funct3==F3_MULHSU)? mulhsuhi : mulhuhi;


// ---- Divide / remainder (multi-cycle restoring division, 32 iterations) ----
// RQ = {remainder, quotient}. Each step shifts RQ left; if RQ[63:32] >= divisor,
// the divisor is subtracted and the quotient bit is 1. After 32 steps RQ[31:0] is
// the unsigned quotient and RQ[63:32] the unsigned remainder.


localparam S_IDLE=2'b00;
localparam S_RUN=2'b01;
localparam S_DONE=2'b10;

reg qfinal,rfinal,divzero,overflow;
reg [1:0] state;
reg [2:0]oplatched;
reg [5:0] count;
reg [31:0] D,alatch;
reg [63:0] RQ,shifted;

wire [31:0] absa= a[31]?(~a + 1'b1):a ;
wire [31:0] absb= b[31]?(~b +1'b1): b ;

wire sdivop= divop& ~funct3[0];


always @(posedge clk)begin
    if (!rst_n)begin
    state<= S_IDLE;
    end 
    else begin
        case (state)

 // S_IDLE: waiting for a divide instruction to appear.
        S_IDLE: begin 
            if(divop)begin
                oplatched<=funct3;
                alatch<=a;
                divzero<=(b==32'b0);
                overflow<=sdivop &&(a==32'h8000_0000) &&(b==32'hFFFF_FFFF);
            
                if(b==32'b0 || (sdivop && (a==32'h8000_0000) &&(b==32'hFFFF_FFFF)))begin
                state<=S_DONE;
                end
                else begin
                D<= sdivop? absb:b;
                RQ<={32'b0, (sdivop?absa:a)};
                qfinal<=sdivop && (a[31] ^ b[31]);
                rfinal<= sdivop&& a[31];
                count<=6'd32;
                state<=S_RUN;
                end
            end
        end

 // S_RUN: one restoring-division step per clock, 32 times.
        S_RUN:begin
            shifted=RQ<<1;
            if(shifted[63:32]>=D)begin
                RQ<={shifted[63:32]-D,shifted[31:1],1'b1};
            end
            else begin
                RQ<=shifted;        
            end

            if(count==6'd1)begin
                state<=S_DONE;
            end
            count<= count- 6'd1;
        end


// S_DONE: result is valid for exactly this one cycle.     
        S_DONE: begin
            state<=S_IDLE;
        end
        
        default: state<=S_IDLE;
        endcase
    end
end        
    
// ---- unsigned quotient/remainder straight out of the FSM
wire [31:0] qunsigned= RQ[31:0];
wire [31:0] runsigned= RQ[63:32];

// ---- apply sign correction / special-case overrides ----
wire [31:0] qsigned= qfinal?(~qunsigned + 1'b1): qunsigned;
wire [31:0] rsigned=rfinal?(~runsigned +1'b1): runsigned;

wire [31:0] divresult= divzero? ((oplatched==F3_DIV || oplatched==F3_DIVU)? 32'hFFFF_FFFF: alatch):
                        overflow?((oplatched==F3_DIV)? 32'h8000_0000: 32'h0000_0000):
                        ((oplatched==F3_DIV)?qsigned:
                        (oplatched==F3_DIVU)?qunsigned:
                        (oplatched==F3_REM)?rsigned:runsigned );


// busy is already high on the launch cycle, so ID/EX is frozen before the next instruction can overwrite the operands.
assign busy= (state==S_RUN) || (state==S_IDLE && divop);
assign done= mulop | (state==S_DONE);
assign result= mulop? mulresult:divresult;

endmodule
