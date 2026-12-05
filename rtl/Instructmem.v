module Instructmem (
    input [31:0] A,
    output [31:0] RD
);
reg [31:0] mem [0:1048575];
initial begin
    $readmemh("program.hex", mem);
end
assign RD = mem[A[21:2]];
endmodule