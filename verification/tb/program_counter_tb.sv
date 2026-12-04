
`timescale 1ns/1ps

module program_counter_tb;

    logic        clk;
    logic        rst_n;
    logic        stall;
    logic        redirect_valid;

    logic [31:0] redirect_pc;
    logic [31:0] pc;
    logic [31:0] pc_plus4;

    int pass_count = 0;
    int fail_count = 0;

    // DUT instantiation
    program_counter dut (

        .clk            (clk),
        .rst_n          (rst_n),
        .stall          (stall),
        .redirect_valid (redirect_valid),
        .redirect_pc    (redirect_pc),
        .pc             (pc),
        .pc_plus4       (pc_plus4)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Self-checking task
    task automatic check_pc(

        input logic [31:0] expected,
        input string       test_name

    );

        if ((pc === expected) &&
            (pc_plus4 === (expected + 32'd4))) begin

            pass_count++;

            $display(
                "PASS: %s PC=%h PC+4=%h",
                test_name, pc, pc_plus4
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%h Actual=%h PC+4=%h",
                test_name, expected, pc, pc_plus4
            );

        end

    endtask

    // Apply inputs and verify next PC
    task automatic step(

        input logic        stall_in,
        input logic        redirect_in,
        input logic [31:0] target,
        input logic [31:0] expected,
        input string       test_name

    );

        @(negedge clk);

        stall          = stall_in;
        redirect_valid = redirect_in;
        redirect_pc    = target;

        @(posedge clk);
        #1;

        check_pc(expected, test_name);

    endtask

    initial begin

        rst_n          = 1;
        stall          = 0;
        redirect_valid = 0;
        redirect_pc    = 0;

        // Test 1: Initial asynchronous reset
        #2;
        rst_n = 0;

        #1;
        check_pc(32'h00000000, "INITIAL_RESET");

        // Release reset away from rising edge
        @(negedge clk);
        rst_n = 1;

        // Test 2: First sequential increment
        @(posedge clk);
        #1;
        check_pc(32'h00000004, "FIRST_INCREMENT");

        // Tests 3 and 4: Sequential execution
        step(0, 0, 0, 32'h00000008,
             "SEQUENTIAL_1");

        step(0, 0, 0, 32'h0000000C,
             "SEQUENTIAL_2");

        // Tests 5 and 6: Pipeline stall
        step(1, 0, 0, 32'h0000000C,
             "STALL_HOLD_1");

        step(1, 0, 0, 32'h0000000C,
             "STALL_HOLD_2");

        // Test 7: Resume after stall
        step(0, 0, 0, 32'h00000010,
             "STALL_RELEASE");

        // Test 8: Forward branch
        step(0, 1, 32'h00000040,
             32'h00000040, "FORWARD_BRANCH");

        // Test 9: Sequential after branch
        step(0, 0, 0, 32'h00000044,
             "AFTER_BRANCH");

        // Test 10: Backward branch
        step(0, 1, 32'h00000010,
             32'h00000010, "BACKWARD_BRANCH");

        // Test 11: Jump redirection
        step(0, 1, 32'h00000100,
             32'h00000100, "JUMP_REDIRECT");

        // Test 12: Redirect overrides stall
        step(1, 1, 32'h00000200,
             32'h00000200, "REDIRECT_PRIORITY");

        // Test 13: Stall after redirection
        step(1, 0, 0, 32'h00000200,
             "STALL_AFTER_REDIRECT");

        // Test 14: Consecutive redirect 1
        step(0, 1, 32'h00000300,
             32'h00000300, "CONSECUTIVE_REDIRECT_1");

        // Test 15: Consecutive redirect 2
        step(0, 1, 32'h00000400,
             32'h00000400, "CONSECUTIVE_REDIRECT_2");

        // Test 16: Ignore inactive redirect address
        step(0, 0, 32'h00000900,
             32'h00000404, "INACTIVE_REDIRECT");

        // Test 17: Redirect to address zero
        step(0, 1, 32'h00000000,
             32'h00000000, "REDIRECT_ZERO");

        // Test 18: Maximum aligned address
        step(0, 1, 32'hFFFFFFFC,
             32'hFFFFFFFC, "MAX_PC");

        // Test 19: 32-bit address wraparound
        step(0, 0, 0, 32'h00000000,
             "PC_WRAPAROUND");

        // Test 20: Nonzero PC before reset
        step(0, 1, 32'h00000500,
             32'h00000500, "BEFORE_RESET");

        // Test 21: Reset overrides stall and redirect
        @(negedge clk);

        stall          = 1;
        redirect_valid = 1;
        redirect_pc    = 32'h00000800;

        #1;
        rst_n = 0;

        #1;
        check_pc(32'h00000000, "RESET_PRIORITY");

        // Test 22: Reset held through clock edge
        @(posedge clk);
        #1;
        check_pc(32'h00000000, "RESET_HOLD");

        // Test 23: Resume after reset
        @(negedge clk);

        stall          = 0;
        redirect_valid = 0;
        rst_n          = 1;

        @(posedge clk);
        #1;

        check_pc(32'h00000004, "RESET_RECOVERY");

        $display("================================");
        $display(" PROGRAM COUNTER VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Program counter verification failed");

        $finish;

    end

endmodule

