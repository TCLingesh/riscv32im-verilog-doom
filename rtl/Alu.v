module Alu (
    input  [31:0] A, B,
    input  [4:0]  ALU,
    output [31:0] Result,
    output        Zero
);
    wire [31:0] add = A + B, sub = A - B, and1 = A & B, or1 = A | B, xor1 = A ^ B;
    wire [31:0] sll = A << B[4:0], srl = A >> B[4:0];
    wire signed [31:0] sra_s = $signed(A) >>> B[4:0];
    wire [31:0] sra = sra_s, passb = B;
    wire [31:0] slt = ($signed(A) < $signed(B)) ? 32'h1 : 32'h0;
    wire [31:0] sltu = (A < B) ? 32'h1 : 32'h0;

    wire signed [63:0] ss = $signed({{32{A[31]}}, A}) * $signed({{32{B[31]}}, B});
    wire signed [63:0] su = $signed({{32{A[31]}}, A}) * $signed({32'd0, B});
    wire        [63:0] uu = {32'd0, A} * {32'd0, B};
    wire [31:0] mul = ss[31:0], mulh = ss[63:32], mulhsu = su[63:32], mulhu = uu[63:32];

    wire signed [31:0] div_s = (B == 32'd0) ? -32'sd1 :
                               ((A == 32'h80000000) && (B == 32'hFFFFFFFF)) ? $signed(32'h80000000) :
                               ($signed(A) / $signed(B));
    wire signed [31:0] rem_s = (B == 32'd0) ? $signed(A) :
                               ((A == 32'h80000000) && (B == 32'hFFFFFFFF)) ? 32'sd0 :
                               ($signed(A) % $signed(B));
    wire [31:0] div = div_s, rem = rem_s;
    wire [31:0] divu = (B == 32'd0) ? 32'hFFFFFFFF : (A / B);
    wire [31:0] remu = (B == 32'd0) ? A : (A % B);

    assign Result = (ALU == 5'b00000) ? add : (ALU == 5'b00001) ? sub :
                    (ALU == 5'b00010) ? and1 : (ALU == 5'b00011) ? or1 :
                    (ALU == 5'b00100) ? xor1 : (ALU == 5'b00101) ? sll :
                    (ALU == 5'b00110) ? srl : (ALU == 5'b00111) ? sra :
                    (ALU == 5'b01000) ? slt : (ALU == 5'b01001) ? sltu :
                    (ALU == 5'b01010) ? passb : (ALU == 5'b01011) ? mul :
                    (ALU == 5'b01100) ? mulh : (ALU == 5'b01101) ? mulhsu :
                    (ALU == 5'b01110) ? mulhu : (ALU == 5'b01111) ? div :
                    (ALU == 5'b10000) ? divu : (ALU == 5'b10001) ? rem :
                    (ALU == 5'b10010) ? remu : 32'b0;
    assign Zero = (Result == 32'b0);
endmodule
