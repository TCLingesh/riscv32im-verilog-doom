module top (
    input         clk,
    input         rst,
    input  [31:0] key_input,
    output        frame_ready
);
    wire [31:0] PC_Top, PC_Next, PCPlus4, PCTarget;
    wire [31:0] RD_Instr, Imm_Ext;
    wire [31:0] RD1_Top, RD2_Top;
    wire [31:0] SrcA, SrcB, ALUResult, ReadData, Result;
    wire [4:0]  ALUcontrol_Top;
    wire [2:0]  Immsrc_Top;
    wire [1:0]  Resultsrc_Top, PCSrc_Top;
    wire        rwrite_Top, ALUa_Top, ALUb_Top, mwrite_Top, Zero_Top;

    PC_module u_pc (
        .clk    (clk),
        .rst    (rst),
        .PCnext (PC_Next),
        .PC     (PC_Top)
    );

    Adder u_pc_plus4 (
        .a (PC_Top),
        .b (32'd4),
        .c (PCPlus4)
    );

    Instructmem u_imem (
        .A  (PC_Top),
        .RD (RD_Instr)
    );

    control_unit u_ctrl (
        .opcode     (RD_Instr[6:0]),
        .func3      (RD_Instr[14:12]),
        .func7      (RD_Instr[31:25]),
        .Zero       (Zero_Top),
        .rwrite     (rwrite_Top),
        .Immsrc     (Immsrc_Top),
        .ALUa       (ALUa_Top),
        .ALUb       (ALUb_Top),
        .mwrite     (mwrite_Top),
        .Resultsrc  (Resultsrc_Top),
        .PCSrc      (PCSrc_Top),
        .ALUcontrol (ALUcontrol_Top)
    );

    Register u_regfile (
        .clk     (clk),
        .rst     (rst),
        .wenable (rwrite_Top),
        .rs1     (RD_Instr[19:15]),
        .rs2     (RD_Instr[24:20]),
        .rd      (RD_Instr[11:7]),
        .write   (Result),
        .rdata1  (RD1_Top),
        .rdata2  (RD2_Top)
    );

    sign_ext u_imm_ext (
        .in  (RD_Instr),
        .src (Immsrc_Top),
        .out (Imm_Ext)
    );

    mux2 u_srca_mux (
        .a (RD1_Top),
        .b (PC_Top),
        .s (ALUa_Top),
        .c (SrcA)
    );

    mux2 u_srcb_mux (
        .a (RD2_Top),
        .b (Imm_Ext),
        .s (ALUb_Top),
        .c (SrcB)
    );

    Alu u_alu (
        .A      (SrcA),
        .B      (SrcB),
        .ALU    (ALUcontrol_Top),
        .Result (ALUResult),
        .Zero   (Zero_Top)
    );

    Adder u_pc_target (
        .a (PC_Top),
        .b (Imm_Ext),
        .c (PCTarget)
    );

    mux4 u_pc_mux (
        .a (PCPlus4),
        .b (PCTarget),
        .c ({ALUResult[31:1], 1'b0}),
        .d (PCPlus4),
        .s (PCSrc_Top),
        .y (PC_Next)
    );
    datamem u_dmem (
        .clk         (clk),
        .wenable     (mwrite_Top),
        .func3       (RD_Instr[14:12]),
        .addr        (ALUResult),
        .wdata       (RD2_Top),
        .key_input   (key_input),
        .frame_ready (frame_ready),
        .rdata       (ReadData)
    );

    mux4 u_result_mux (
        .a (ALUResult),
        .b (ReadData),
        .c (PCPlus4),
        .d (32'd0),
        .s (Resultsrc_Top),
        .y (Result)
    );

endmodule