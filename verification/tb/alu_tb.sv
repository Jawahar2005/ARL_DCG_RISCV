
`timescale 1ns/1ps

module alu_tb;

    import riscv_pkg::*;

    logic [31:0] operand_a;
    logic [31:0] operand_b;

    alu_op_t alu_ctrl;

    logic [31:0] result;
    logic        zero;

    int pass_count = 0;
    int fail_count = 0;

    alu dut (
        .operand_a (operand_a),
        .operand_b (operand_b),
        .alu_ctrl  (alu_ctrl),
        .result    (result),
        .zero      (zero)
    );

    task automatic check_result (

        input logic [31:0] a,
        input logic [31:0] b,
        input alu_op_t     op,
        input logic [31:0] expected,
        input string       test_name

    );

        operand_a = a;
        operand_b = b;
        alu_ctrl  = op;

        #10;

        if ((result === expected) &&
            (zero === (expected == 32'd0))) begin

            pass_count++;

            $display(
                "PASS: %s A=%h B=%h Result=%h",
                test_name, a, b, result
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%h Actual=%h Zero=%b",
                test_name, expected, result, zero
            );

        end

    endtask

    initial begin

        // Arithmetic operations

        check_result(10, 20, ALU_ADD,
                     30, "ADD");

        check_result(20, 10, ALU_SUB,
                     10, "SUB");

        // Logical operations

        check_result(12, 10, ALU_AND,
                     8, "AND");

        check_result(12, 10, ALU_OR,
                     14, "OR");

        check_result(12, 10, ALU_XOR,
                     6, "XOR");

        // Shift operations

        check_result(5, 2, ALU_SLL,
                     20, "SLL");

        check_result(20, 2, ALU_SRL,
                     5, "SRL");

        check_result(32'hFFFFFFF0, 2,
                     ALU_SRA, 32'hFFFFFFFC,
                     "SRA");

        // Signed and unsigned comparisons

        check_result(32'hFFFFFFFF, 1,
                     ALU_SLT, 1,
                     "SLT");

        check_result(32'hFFFFFFFF, 1,
                     ALU_SLTU, 0,
                     "SLTU");

        // Pass operand B

        check_result(0, 32'h12345000,
                     ALU_PASS_B, 32'h12345000,
                     "PASS_B");

        // Corner cases

        check_result(32'hFFFFFFFF, 1,
                     ALU_ADD, 0,
                     "ADD_OVERFLOW");

        check_result(0, 1,
                     ALU_SUB, 32'hFFFFFFFF,
                     "SUB_UNDERFLOW");

        check_result(100, 100,
                     ALU_SUB, 0,
                     "ZERO_FLAG");

        check_result(1, 31,
                     ALU_SLL, 32'h80000000,
                     "MAX_SHIFT");

        check_result(32'h80000000, 31,
                     ALU_SRA, 32'hFFFFFFFF,
                     "SIGNED_SHIFT");

        check_result(1, 32,
                     ALU_SLL, 1,
                     "SHIFT_MASK");

        check_result(32'h80000000,
                     32'h7FFFFFFF,
                     ALU_SLT, 1,
                     "SIGNED_BOUNDARY");

        check_result(32'h80000000,
                     32'h7FFFFFFF,
                     ALU_SLTU, 0,
                     "UNSIGNED_BOUNDARY");

        check_result(10, 20,
                     alu_op_t'(4'hF), 0,
                     "INVALID_ALU_CONTROL");

        $display("==========================");
        $display(" ALU VERIFICATION REPORT ");
        $display("==========================");
        $display("Passed : %0d", pass_count);
        $display("Failed : %0d", fail_count);
        $display("==========================");

        if (fail_count != 0)
            $fatal(1, "ALU verification failed");

        $finish;

    end

endmodule

