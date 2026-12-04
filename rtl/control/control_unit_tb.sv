
`timescale 1ns/1ps

module control_unit_tb;

    logic [6:0] opcode;
    logic [2:0] funct3;
    logic [6:0] funct7;

    logic [3:0] alu_ctrl;
    logic       alu_illegal;

    logic reg_write;
    logic mem_read;
    logic mem_write;

    logic branch;
    logic jump;
    logic jalr;

    logic [2:0] imm_sel;
    logic [1:0] src_a_sel;
    logic       src_b_sel;
    logic [1:0] wb_sel;

    logic [1:0] mem_size;
    logic       load_unsigned;
    logic       illegal;

    int pass_count = 0;
    int fail_count = 0;

    // ALU Control integration
    alu_control alu_ctrl_dut (

        .opcode   (opcode),
        .funct3   (funct3),
        .funct7   (funct7),
        .alu_ctrl (alu_ctrl),
        .illegal  (alu_illegal)

    );

    // Main Control Unit
    control_unit dut (

        .opcode        (opcode),
        .funct3        (funct3),
        .alu_illegal   (alu_illegal),

        .reg_write     (reg_write),
        .mem_read      (mem_read),
        .mem_write     (mem_write),

        .branch        (branch),
        .jump          (jump),
        .jalr          (jalr),

        .imm_sel       (imm_sel),
        .src_a_sel     (src_a_sel),
        .src_b_sel     (src_b_sel),
        .wb_sel        (wb_sel),

        .mem_size      (mem_size),
        .load_unsigned (load_unsigned),
        .illegal       (illegal)

    );

    // Pack all control signals for comparison
    logic [16:0] actual;

    assign actual = {

        reg_write,
        mem_read,
        mem_write,
        branch,
        jump,
        jalr,

        imm_sel,
        src_a_sel,
        src_b_sel,
        wb_sel,

        mem_size,
        load_unsigned

    };

    task automatic check(

        input logic [6:0] op,
        input logic [2:0] f3,
        input logic [6:0] f7,

        input logic [5:0] enables,
        input logic [2:0] imm,
        input logic [1:0] src_a,
        input logic       src_b,
        input logic [1:0] wb,
        input logic [1:0] size,
        input logic       unsign,

        input logic       exp_illegal,
        input string      name

    );

        logic [16:0] expected;

        opcode = op;
        funct3 = f3;
        funct7 = f7;

        expected = {

            enables,
            imm,
            src_a,
            src_b,
            wb,
            size,
            unsign

        };

        #10;

        if ((actual === expected) &&
            (illegal === exp_illegal)) begin

            pass_count++;

            $display(
                "PASS: %s Control=%h Illegal=%b",
                name, actual, illegal
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%h Actual=%h",
                name, expected, actual
            );

            $display(
                "Expected illegal=%b Actual=%b",
                exp_illegal, illegal
            );

        end

    endtask

    initial begin

        // enables order:
        // {reg_write, mem_read, mem_write,
        //  branch, jump, jalr}

        // R-type instructions
        check('h33, 0, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "ADD");

        check('h33, 0, 'h20, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SUB");

        check('h33, 7, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "AND");

        check('h33, 6, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "OR");

        check('h33, 4, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "XOR");

        check('h33, 1, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SLL");

        check('h33, 5, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SRL");

        check('h33, 5, 'h20, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SRA");

        check('h33, 2, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SLT");

        check('h33, 3, 'h00, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "SLTU");

        // I-type arithmetic
        check('h13, 0, 'h7F, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "ADDI");

        check('h13, 7, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "ANDI");

        check('h13, 6, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "ORI");

        check('h13, 4, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "XORI");

        check('h13, 1, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "SLLI");

        check('h13, 5, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "SRLI");

        check('h13, 5, 'h20, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "SRAI");

        check('h13, 2, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "SLTI");

        check('h13, 3, 'h00, 6'b100000,
              0, 0, 1, 0, 2, 0, 0, "SLTIU");

        // Load instructions
        check('h03, 0, 0, 6'b110000,
              0, 0, 1, 1, 0, 0, 0, "LB");

        check('h03, 1, 0, 6'b110000,
              0, 0, 1, 1, 1, 0, 0, "LH");

        check('h03, 2, 0, 6'b110000,
              0, 0, 1, 1, 2, 0, 0, "LW");

        check('h03, 4, 0, 6'b110000,
              0, 0, 1, 1, 0, 1, 0, "LBU");

        check('h03, 5, 0, 6'b110000,
              0, 0, 1, 1, 1, 1, 0, "LHU");

        // Store instructions
        check('h23, 0, 0, 6'b001000,
              1, 0, 1, 0, 0, 0, 0, "SB");

        check('h23, 1, 0, 6'b001000,
              1, 0, 1, 0, 1, 0, 0, "SH");

        check('h23, 2, 0, 6'b001000,
              1, 0, 1, 0, 2, 0, 0, "SW");

        // Branch instructions
        check('h63, 0, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BEQ");

        check('h63, 1, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BNE");

        check('h63, 4, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BLT");

        check('h63, 5, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BGE");

        check('h63, 6, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BLTU");

        check('h63, 7, 0, 6'b000100,
              2, 0, 0, 0, 2, 0, 0, "BGEU");

        // Upper immediate instructions
        check('h37, 0, 0, 6'b100000,
              3, 2, 1, 3, 2, 0, 0, "LUI");

        check('h17, 0, 0, 6'b100000,
              3, 1, 1, 0, 2, 0, 0, "AUIPC");

        // Jump instructions
        check('h6F, 0, 0, 6'b100010,
              4, 1, 1, 2, 2, 0, 0, "JAL");

        check('h67, 0, 0, 6'b100011,
              0, 0, 1, 2, 2, 0, 0, "JALR");

        // Illegal instructions
        check('h33, 0, 'h01, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "MUL_UNSUPPORTED");

        check('h13, 1, 'h20, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_SLLI");

        check('h13, 5, 'h01, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_SHIFT");

        check('h03, 3, 0, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_LOAD");

        check('h23, 7, 0, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_STORE");

        check('h63, 2, 0, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_BRANCH");

        check('h67, 1, 0, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_JALR");

        check('h7F, 0, 0, 6'b000000,
              0, 0, 0, 0, 2, 0, 1, "INVALID_OPCODE");

        // Recovery after illegal instruction
        check('h33, 0, 0, 6'b100000,
              0, 0, 0, 0, 2, 0, 0, "LEGAL_RECOVERY");

        $display("================================");
        $display(" MAIN CONTROL UNIT REPORT");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Control unit verification failed");

        $finish;

    end

endmodule

