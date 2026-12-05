module control_unit (
    input      [6:0] opcode,
    input      [2:0] func3,
    input      [6:0] func7,
    input            Zero,
    output           rwrite,
    output     [2:0] Immsrc,
    output           ALUa,
    output           ALUb,
    output           mwrite,
    output     [1:0] Resultsrc,
    output reg [1:0] PCSrc,
    output     [4:0] ALUcontrol
);

    wire       Branch, Jump, JumpReg;
    wire [1:0] ALUop;
    reg        btaken;

    maindecode main (
        .opcode    (opcode),
        .rwrite    (rwrite),
        .ALUa      (ALUa),
        .ALUb      (ALUb),
        .mwrite    (mwrite),
        .Branch    (Branch),
        .Jump      (Jump),
        .JumpReg   (JumpReg),
        .Resultsrc (Resultsrc),
        .ALUop     (ALUop),
        .Immsrc    (Immsrc)
    );

    ALUdecode alu (
        .ALUop      (ALUop),
        .func3      (func3),
        .func7      (func7),
        .op5        (opcode[5]),
        .ALUcontrol (ALUcontrol)
    );

    always @(*) begin
        case (func3)
            3'b000:  btaken =  Zero;
            3'b001:  btaken = ~Zero;
            3'b100:  btaken = ~Zero;
            3'b101:  btaken =  Zero;
            3'b110:  btaken = ~Zero;
            3'b111:  btaken =  Zero;
            default: btaken = 1'b0;
        endcase

        if (JumpReg)
            PCSrc = 2'b10;
        else if (Jump || (Branch && btaken))
            PCSrc = 2'b01;
        else
            PCSrc = 2'b00;
    end

endmodule