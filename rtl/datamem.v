module datamem (
    input clk, wenable,
    input [2:0] func3,
    input [31:0] addr, wdata,
    input [31:0] key_input,
    output reg frame_ready,
    output reg [31:0] rdata
);
    reg [31:0] ram [0:4194303] /* verilator public */;
    reg [31:0] fb  [0:63999] /* verilator public */;

    wire [21:0] waddr;
    wire [15:0] fb_addr;
    wire [1:0]  off;
    reg  [31:0] cycle_cnt;

    wire [31:0] raw;
    reg  [7:0]  selectbyte;
    reg  [15:0] half;

    assign waddr   = addr[23:2];
    assign fb_addr = addr[17:2];
    assign off     = addr[1:0];
    assign raw     = (addr[31:28] == 4'h2) ? fb[fb_addr] : ram[waddr];

    initial begin
        cycle_cnt = 32'd0;
        $readmemh("data.hex", ram);
    end

    always @(posedge clk) begin
        frame_ready <= 1'b0;
        if (wenable == 1'b1) begin
            if (addr == 32'h10000000) begin
                $write("%c", wdata[7:0]);
                $fflush();
            end
            else if (addr == 32'h10000008) begin
                frame_ready <= 1'b1;
            end
            else if (addr[31:28] == 4'h2) begin
                fb[fb_addr] <= wdata;
            end
            else begin
                if (func3 == 3'b000) begin
                    if (off == 2'b00)      ram[waddr][7:0]   <= wdata[7:0];
                    else if (off == 2'b01) ram[waddr][15:8]  <= wdata[7:0];
                    else if (off == 2'b10) ram[waddr][23:16] <= wdata[7:0];
                    else if (off == 2'b11) ram[waddr][31:24] <= wdata[7:0];
                end
                else if (func3 == 3'b001) begin
                    if (off[1] == 1'b0)    ram[waddr][15:0]  <= wdata[15:0];
                    else if (off[1] == 1'b1) ram[waddr][31:16] <= wdata[15:0];
                end
                else if (func3 == 3'b010) begin
                    ram[waddr] <= wdata;
                end
            end
        end
        cycle_cnt <= cycle_cnt + 32'd1;
    end

    always @(*) begin
        case (off)
            2'b00: selectbyte = raw[7:0];
            2'b01: selectbyte = raw[15:8];
            2'b10: selectbyte = raw[23:16];
            2'b11: selectbyte = raw[31:24];
        endcase
        half = (off[1] == 1'b0) ? raw[15:0] : raw[31:16];

        if (addr == 32'h10000004)
            rdata = cycle_cnt;
        else if (addr == 32'h1000000C)
            rdata = key_input;
        else begin
            case (func3)
                3'b000:  rdata = {{24{selectbyte[7]}}, selectbyte};
                3'b001:  rdata = {{16{half[15]}}, half};
                3'b010:  rdata = raw;
                3'b100:  rdata = {24'd0, selectbyte};
                3'b101:  rdata = {16'd0, half};
                default: rdata = 32'd0;
            endcase
        end
    end
endmodule