module maindecode (
    input [6:0] opcode,
    output reg rwrite,ALUa,ALUb,mwrite,Branch,Jump,JumpReg,
    output reg [1:0] Resultsrc,ALUop,
    output reg [2:0] Immsrc
);
    always @(*) begin
rwrite    = 1'b0;
        ALUa      = 1'b0;
        ALUb      = 1'b0;
        mwrite    = 1'b0;
        Branch    = 1'b0;
        Jump      = 1'b0;
        JumpReg   = 1'b0;
        Resultsrc = 2'b00;
        ALUop     = 2'b00;
        Immsrc    = 3'b000;
       case (opcode)
            7'b0110011: begin
                rwrite=1'b1;
                ALUop=2'b10;

            end
            7'b0010011:begin
                rwrite=1'b1;
                Immsrc=3'b000;
                ALUb=1'b1;
                ALUop=2'b10;
            end
            7'b0000011:begin
                rwrite=1'b1;
                Immsrc=3'b000;
                ALUb=1'b1;
                Resultsrc=2'b01;
                ALUop=2'b00;                
            end
            7'b0100011:begin
                Immsrc=3'b001;
                ALUb=1'b1;
                mwrite=1'b1;
                ALUop=2'b00;
            end
            7'b1100011:begin
                
                Immsrc=3'b010;
                Branch=1'b1;
                ALUop=2'b01;
            end
            7'b1101111:begin
               rwrite=1'b1;
               Immsrc=3'b100;
               Resultsrc=2'b10;
               Jump=1'b1; 
            end
            7'b1100111:begin
               rwrite=1'b1;
               Immsrc=3'b000;
               Resultsrc=2'b10;
               ALUb=1'b1;
               JumpReg=1'b1;
               ALUop=2'b00; 
            end
            7'b0110111:begin
               rwrite=1'b1;
               Immsrc=3'b011;
               ALUb=1'b1;
               ALUop=2'b11; 
            end
            7'b0010111: begin 
                rwrite  = 1'b1;
                Immsrc    = 3'b011;
                ALUa   = 1'b1;
                ALUb   = 1'b1;
                ALUop     = 2'b00;
            end
            default:;
        endcase 
    end
endmodule