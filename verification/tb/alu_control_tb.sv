
`timescale 1ns/1ps

module alu_control_tb;

    logic [6:0] opcode;
    logic [2:0] funct3;
    logic [6:0] funct7;

    logic [3:0] alu_ctrl;
    logic       illegal;

    int pass_count = 0;
    int fail_count = 0;

    alu_control dut (

        .opcode   (opcode),
        .funct3   (funct3),
        .funct7   (funct7),
        .alu_ctrl (alu_ctrl),
        .illegal  (illegal)

    );

    task automatic check(

        input logic [6:0] op,
        input logic [2:0] f3,
        input logic [6:0] f7,
        input logic [3:0] expected_ctrl,
        input logic       expected_illegal,
        input string      name

    );

        opcode = op;
        funct3 = f3;
        funct7 = f7;

        #10;

        if ((alu_ctrl === expected_ctrl) &&
            (illegal === expected_illegal)) begin

            pass_count++;

            $display(
                "PASS: %s CTRL=%b Illegal=%b",
                name, alu_ctrl, illegal
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%b Actual=%b Illegal=%b",
                name, expected_ctrl,
                alu_ctrl, illegal
            );

        end

    endtask

    initial begin

        // R-type instructions

        check(7'h33, 3'h0, 7'h00, 4'h0, 0, "ADD");
        check(7'h33, 3'h0, 7'h20, 4'h1, 0, "SUB");
        check(7'h33, 3'h7, 7'h00, 4'h2, 0, "AND");
        check(7'h33, 3'h6, 7'h00, 4'h3, 0, "OR");
        check(7'h33, 3'h4, 7'h00, 4'h4, 0, "XOR");
        check(7'h33, 3'h1, 7'h00, 4'h5, 0, "SLL");
        check(7'h33, 3'h5, 7'h00, 4'h6, 0, "SRL");
        check(7'h33, 3'h5, 7'h20, 4'h7, 0, "SRA");
        check(7'h33, 3'h2, 7'h00, 4'h8, 0, "SLT");
        check(7'h33, 3'h3, 7'h00, 4'h9, 0, "SLTU");

        // I-type arithmetic instructions

        check(7'h13, 3'h0, 7'h7F, 4'h0, 0, "ADDI");
        check(7'h13, 3'h7, 7'h7F, 4'h2, 0, "ANDI");
        check(7'h13, 3'h6, 7'h00, 4'h3, 0, "ORI");
        check(7'h13, 3'h4, 7'h00, 4'h4, 0, "XORI");
        check(7'h13, 3'h1, 7'h00, 4'h5, 0, "SLLI");
        check(7'h13, 3'h5, 7'h00, 4'h6, 0, "SRLI");
        check(7'h13, 3'h5, 7'h20, 4'h7, 0, "SRAI");
        check(7'h13, 3'h2, 7'h00, 4'h8, 0, "SLTI");
        check(7'h13, 3'h3, 7'h00, 4'h9, 0, "SLTIU");

        // Load instructions

        check(7'h03, 3'h0, 7'h00, 4'h0, 0, "LB");
        check(7'h03, 3'h1, 7'h00, 4'h0, 0, "LH");
        check(7'h03, 3'h2, 7'h00, 4'h0, 0, "LW");
        check(7'h03, 3'h4, 7'h00, 4'h0, 0, "LBU");
        check(7'h03, 3'h5, 7'h00, 4'h0, 0, "LHU");

        // Store instructions

        check(7'h23, 3'h0, 7'h00, 4'h0, 0, "SB");
        check(7'h23, 3'h1, 7'h00, 4'h0, 0, "SH");
        check(7'h23, 3'h2, 7'h00, 4'h0, 0, "SW");

        // Branch instructions

        check(7'h63, 3'h0, 7'h00, 4'h1, 0, "BEQ");
        check(7'h63, 3'h1, 7'h00, 4'h1, 0, "BNE");
        check(7'h63, 3'h4, 7'h00, 4'h1, 0, "BLT");
        check(7'h63, 3'h5, 7'h00, 4'h1, 0, "BGE");
        check(7'h63, 3'h6, 7'h00, 4'h1, 0, "BLTU");
        check(7'h63, 3'h7, 7'h00, 4'h1, 0, "BGEU");

        // Upper immediate instructions

        check(7'h37, 3'h0, 7'h00, 4'hA, 0, "LUI");
        check(7'h17, 3'h0, 7'h00, 4'h0, 0, "AUIPC");

        // Jump instructions

        check(7'h6F, 3'h0, 7'h00, 4'h0, 0, "JAL");
        check(7'h67, 3'h0, 7'h00, 4'h0, 0, "JALR");

        // Illegal instruction encodings

        check(7'h33, 3'h0, 7'h01, 4'h0, 1, "UNSUPPORTED_MUL");

        check(7'h13, 3'h1, 7'h20, 4'h0, 1, "INVALID_SLLI");

        check(7'h13, 3'h5, 7'h01, 4'h0, 1, "INVALID_SHIFT");

        check(7'h03, 3'h3, 7'h00, 4'h0, 1, "INVALID_LOAD");

        check(7'h23, 3'h7, 7'h00, 4'h0, 1, "INVALID_STORE");

        check(7'h63, 3'h2, 7'h00, 4'h1, 1, "INVALID_BRANCH");

        check(7'h67, 3'h1, 7'h00, 4'h0, 1, "INVALID_JALR");

        check(7'h7F, 3'h0, 7'h00, 4'h0, 1, "INVALID_OPCODE");

        $display("================================");
        $display(" ALU CONTROL VERIFICATION REPORT");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "ALU control verification failed");

        $finish;

    end

endmodule

