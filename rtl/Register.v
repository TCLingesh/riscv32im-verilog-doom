module Register (
    input clk, rst, wenable,
    input [4:0] rs1, rs2, rd,
    input [31:0] write,
    output [31:0] rdata1, rdata2
);
reg [31:0] registers[31:0];
integer i;
assign rdata1=(rs1==0)?32'b0:registers[rs1];
assign rdata2=(rs2==0)?32'b0:registers[rs2];
always @(posedge clk) begin
    if (rst==1'b1)begin
        for(i=0; i<=31;i=i+1)begin
            registers[i]<=0;
        end
    end
    else if (wenable && (rd != 5'd0))
    registers[rd]<=write;
end
    
endmodule