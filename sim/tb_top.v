`timescale 1ns/1ps
module tb_top;
    reg clk, rst;
    reg [31:0] key_input;
    wire frame_ready;
    top uut (.clk(clk), .rst(rst), .key_input(key_input), .frame_ready(frame_ready));
    initial begin clk = 0; forever #5 clk = ~clk; end
    initial begin
        rst = 1; key_input = 0; #20; rst = 0; #2000; $finish;
    end
endmodule
