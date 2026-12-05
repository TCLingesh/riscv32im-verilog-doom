module ALUdecode (
    input [1:0] ALUop,input [2:0] func3,input [6:0] func7,
    input op5,
    output reg [4:0] ALUcontrol
);
always @(*) begin
    ALUcontrol = 5'b00000;
    case (ALUop)
        2'b00:begin
            ALUcontrol=5'b00000;
        end 
        2'b11:begin
            ALUcontrol=5'b01010;
        end
        2'b01:begin
            case (func3)
                3'b000:ALUcontrol= 5'b00001;
                3'b001:ALUcontrol= 5'b00001;
                3'b100:ALUcontrol=5'b01000;
                3'b101:ALUcontrol=5'b01000;
                3'b110:ALUcontrol=5'b01001;
                3'b111:ALUcontrol=5'b01001;
                default: ;
            endcase
        end
        2'b10:begin
            if(op5==1 & func7==7'b0000001)begin
                case (func3)
                        3'b000: ALUcontrol = 5'b01011;
                        3'b001: ALUcontrol = 5'b01100;
                        3'b010: ALUcontrol = 5'b01101;
                        3'b011: ALUcontrol = 5'b01110;
                        3'b100: ALUcontrol = 5'b01111;
                        3'b101: ALUcontrol = 5'b10000;
                        3'b110: ALUcontrol = 5'b10001;
                        3'b111: ALUcontrol = 5'b10010;
                    endcase
            end else begin
                case (func3)
                        3'b000:  ALUcontrol = (op5 && func7[5]) ? 5'b00001 : 5'b00000;
                        3'b001:  ALUcontrol = 5'b00101;
                        3'b010:  ALUcontrol = 5'b01000;
                        3'b011:  ALUcontrol = 5'b01001;
                        3'b100:  ALUcontrol = 5'b00100;
                        3'b101:  ALUcontrol = func7[5] ? 5'b00111 : 5'b00110;
                        3'b110:  ALUcontrol = 5'b00011;
                        3'b111:  ALUcontrol = 5'b00010;
                    endcase

            end
        end
        default: ;
    endcase
end
    
endmodule