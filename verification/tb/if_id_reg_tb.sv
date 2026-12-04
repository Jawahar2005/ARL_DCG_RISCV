
`timescale 1ns/1ps

module if_id_reg_tb;

    logic clk;
    logic rst_n;

    logic stall;
    logic flush;

    logic        if_valid;
    logic [31:0] if_pc;
    logic [31:0] if_pc_plus4;
    logic [31:0] if_instruction;

    logic        id_valid;
    logic [31:0] id_pc;
    logic [31:0] id_pc_plus4;
    logic [31:0] id_instruction;

    int pass_count = 0;
    int fail_count = 0;

    localparam logic [31:0] NOP =
        32'h00000013;

    // Device under test
    if_id_reg dut (

        .clk            (clk),
        .rst_n          (rst_n),

        .stall          (stall),
        .flush          (flush),

        .if_valid       (if_valid),
        .if_pc          (if_pc),
        .if_pc_plus4    (if_pc_plus4),
        .if_instruction (if_instruction),

        .id_valid       (id_valid),
        .id_pc          (id_pc),
        .id_pc_plus4    (id_pc_plus4),
        .id_instruction (id_instruction)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Verify all pipeline register outputs
    task automatic check_outputs(

        input logic        exp_valid,
        input logic [31:0] exp_pc,
        input logic [31:0] exp_pc4,
        input logic [31:0] exp_instr,
        input string       test_name

    );

        if ((id_valid       === exp_valid) &&
            (id_pc          === exp_pc)    &&
            (id_pc_plus4    === exp_pc4)   &&
            (id_instruction === exp_instr)) begin

            pass_count++;

            $display(
                "PASS: %s VALID=%b PC=%h PC4=%h INSTR=%h",
                test_name,
                id_valid,
                id_pc,
                id_pc_plus4,
                id_instruction
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

            $display(
                "VALID Expected=%b Actual=%b",
                exp_valid, id_valid
            );

            $display(
                "PC Expected=%h Actual=%h",
                exp_pc, id_pc
            );

            $display(
                "PC4 Expected=%h Actual=%h",
                exp_pc4, id_pc_plus4
            );

            $display(
                "INSTR Expected=%h Actual=%h",
                exp_instr, id_instruction
            );

        end

    endtask

    // Drive inputs before rising edge
    task automatic drive_and_check(

        input logic        stall_in,
        input logic        flush_in,
        input logic        valid_in,

        input logic [31:0] pc_in,
        input logic [31:0] instr_in,

        input logic        exp_valid,
        input logic [31:0] exp_pc,
        input logic [31:0] exp_pc4,
        input logic [31:0] exp_instr,

        input string       test_name

    );

        @(negedge clk);

        stall          = stall_in;
        flush          = flush_in;

        if_valid       = valid_in;
        if_pc          = pc_in;
        if_pc_plus4    = pc_in + 32'd4;
        if_instruction = instr_in;

        @(posedge clk);

        // Wait for nonblocking assignments
        #1;

        check_outputs(
            exp_valid,
            exp_pc,
            exp_pc4,
            exp_instr,
            test_name
        );

    endtask

    initial begin

        rst_n          = 1'b1;

        stall          = 1'b0;
        flush          = 1'b0;

        if_valid       = 1'b0;
        if_pc          = 32'd0;
        if_pc_plus4    = 32'd0;
        if_instruction = NOP;

        // ============================
        // Test 1: Asynchronous reset
        // ============================

        #2;
        rst_n = 0;

        #1;

        check_outputs(
            0, 0, 0, NOP,
            "INITIAL_ASYNC_RESET"
        );

        @(negedge clk);
        rst_n = 1;

        // ============================
        // Normal pipeline transfers
        // ============================

        // Test 2: ADDI x1, x0, 5
        drive_and_check(
            0, 0, 1,
            32'h00000100,
            32'h00500093,
            1,
            32'h00000100,
            32'h00000104,
            32'h00500093,
            "NORMAL_ADDI_TRANSFER"
        );

        // Test 3: ADD x3, x1, x2
        drive_and_check(
            0, 0, 1,
            32'h00000104,
            32'h002081B3,
            1,
            32'h00000104,
            32'h00000108,
            32'h002081B3,
            "BACK_TO_BACK_ADD"
        );

        // Test 4: LW x5, 0(x1)
        drive_and_check(
            0, 0, 1,
            32'h00000108,
            32'h0000A283,
            1,
            32'h00000108,
            32'h0000010C,
            32'h0000A283,
            "LOAD_INSTRUCTION_TRANSFER"
        );

        // ============================
        // Stall tests
        // ============================

        // Test 5: Single-cycle stall
        drive_and_check(
            1, 0, 1,
            32'h0000010C,
            32'h0060A023,
            1,
            32'h00000108,
            32'h0000010C,
            32'h0000A283,
            "SINGLE_CYCLE_STALL"
        );

        // Test 6: Continued stall
        drive_and_check(
            1, 0, 1,
            32'h00000110,
            32'h00100313,
            1,
            32'h00000108,
            32'h0000010C,
            32'h0000A283,
            "MULTI_CYCLE_STALL"
        );

        // Test 7: Invalid fetch during stall
        drive_and_check(
            1, 0, 0,
            32'h00000114,
            NOP,
            1,
            32'h00000108,
            32'h0000010C,
            32'h0000A283,
            "STALL_WITH_INVALID_FETCH"
        );

        // Test 8: Resume after stall
        drive_and_check(
            0, 0, 1,
            32'h0000010C,
            32'h0060A023,
            1,
            32'h0000010C,
            32'h00000110,
            32'h0060A023,
            "STALL_RELEASE"
        );

        // ============================
        // Flush tests
        // ============================

        // Test 9: Branch flush
        drive_and_check(
            0, 1, 1,
            32'h00000110,
            32'h00100313,
            0, 0, 0, NOP,
            "BRANCH_FLUSH"
        );

        // Test 10: Repeated flush
        drive_and_check(
            0, 1, 1,
            32'h00000114,
            32'h00200393,
            0, 0, 0, NOP,
            "REPEATED_FLUSH"
        );

        // Test 11: Branch target fetch
        drive_and_check(
            0, 0, 1,
            32'h00000200,
            32'h00A00293,
            1,
            32'h00000200,
            32'h00000204,
            32'h00A00293,
            "RECOVERY_AFTER_FLUSH"
        );

        // Test 12: Flush must override stall
        drive_and_check(
            1, 1, 1,
            32'h00000204,
            32'h00100313,
            0, 0, 0, NOP,
            "FLUSH_OVERRIDES_STALL"
        );

        // Test 13: Stall retains bubble
        drive_and_check(
            1, 0, 1,
            32'h00000300,
            32'h00500093,
            0, 0, 0, NOP,
            "STALL_RETAINS_BUBBLE"
        );

        // ============================
        // NOP and validity tests
        // ============================

        // Test 14: Real NOP is valid
        drive_and_check(
            0, 0, 1,
            32'h00000300,
            NOP,
            1,
            32'h00000300,
            32'h00000304,
            NOP,
            "VALID_NOP_INSTRUCTION"
        );

        // Test 15: Invalid fetch becomes bubble
        drive_and_check(
            0, 0, 0,
            32'h00000304,
            32'hFFFFFFFF,
            0, 0, 0, NOP,
            "INVALID_FETCH_BUBBLE"
        );

        // Test 16: Consecutive invalid fetch
        drive_and_check(
            0, 0, 0,
            32'h00000308,
            32'h00500093,
            0, 0, 0, NOP,
            "CONSECUTIVE_BUBBLE"
        );

        // Test 17: Valid instruction recovery
        drive_and_check(
            0, 0, 1,
            32'h0000030C,
            32'h123452B7,
            1,
            32'h0000030C,
            32'h00000310,
            32'h123452B7,
            "VALID_AFTER_BUBBLE"
        );

        // ============================
        // Boundary tests
        // ============================

        // Test 18: PC zero
        drive_and_check(
            0, 0, 1,
            32'h00000000,
            32'h00500093,
            1,
            32'h00000000,
            32'h00000004,
            32'h00500093,
            "ZERO_PC"
        );

        // Test 19: PC + 4 wraparound
        drive_and_check(
            0, 0, 1,
            32'hFFFFFFFC,
            32'h00500093,
            1,
            32'hFFFFFFFC,
            32'h00000000,
            32'h00500093,
            "PC_WRAPAROUND"
        );

        // Test 20: Raw instruction preservation
        drive_and_check(
            0, 0, 1,
            32'h00000400,
            32'hFFFFFFFF,
            1,
            32'h00000400,
            32'h00000404,
            32'hFFFFFFFF,
            "RAW_INSTRUCTION_PRESERVATION"
        );

        // Test 21: Identical input capture
        drive_and_check(
            0, 0, 1,
            32'h00000400,
            32'hFFFFFFFF,
            1,
            32'h00000400,
            32'h00000404,
            32'hFFFFFFFF,
            "IDENTICAL_DATA_CAPTURE"
        );

        // ============================
        // Clock-edge behavior
        // ============================

        // Test 22:
        // Inputs change at falling edge.
        // Outputs must remain unchanged.

        @(negedge clk);

        if_valid       = 1;
        if_pc          = 32'h00000500;
        if_pc_plus4    = 32'h00000504;
        if_instruction = 32'h00100093;

        #1;

        check_outputs(
            1,
            32'h00000400,
            32'h00000404,
            32'hFFFFFFFF,
            "NO_UPDATE_ON_FALLING_EDGE"
        );

        // Test 23: Update at rising edge
        @(posedge clk);
        #1;

        check_outputs(
            1,
            32'h00000500,
            32'h00000504,
            32'h00100093,
            "RISING_EDGE_CAPTURE"
        );

        // ============================
        // Reset priority tests
        // ============================

        // Test 24: Reset during stall
        @(negedge clk);

        stall = 1;
        flush = 0;

        #1;
        rst_n = 0;

        #1;

        check_outputs(
            0, 0, 0, NOP,
            "RESET_DURING_STALL"
        );

        // Test 25: Reset overrides all
        flush = 1;

        @(posedge clk);
        #1;

        check_outputs(
            0, 0, 0, NOP,
            "RESET_OVERRIDES_ALL"
        );

        // Test 26: Recovery after reset
        @(negedge clk);

        rst_n = 1;

        drive_and_check(
            0, 0, 1,
            32'h00000000,
            32'h00500093,
            1,
            32'h00000000,
            32'h00000004,
            32'h00500093,
            "RECOVERY_AFTER_RESET"
        );

        // ============================
        // Final verification report
        // ============================

        $display("================================");
        $display(" IF/ID REGISTER VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "IF/ID verification failed");

        $finish;

    end

endmodule

