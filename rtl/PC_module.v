module PC_module (
    input clk, rst, input [31:0] PCnext, output reg [31:0] PC
);
    always @(posedge clk) begin
        if(rst==1'b1)
        PC<=32'b0;
        else 
        PC<=PCnext;
    end
    
endmodule