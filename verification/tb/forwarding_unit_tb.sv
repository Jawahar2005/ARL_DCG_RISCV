
`timescale 1ns/1ps

module forwarding_unit_tb;

    logic id_valid;
    logic id_illegal;

    logic [4:0] id_rs1_addr;
    logic [4:0] id_rs2_addr;

    logic id_rs1_required;
    logic id_rs2_required;

    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;

    logic ex_valid;
    logic ex_illegal;
    logic ex_reg_write;

    logic [4:0] ex_rd_addr;

    logic ex_result_ready;
    logic [31:0] ex_wb_data;

    logic forward_rs1;
    logic forward_rs2;

    logic rs1_dependency;
    logic rs2_dependency;
    logic dependency_stall;

    logic [31:0] rs1_forwarded_data;
    logic [31:0] rs2_forwarded_data;

    int pass_count = 0;
    int fail_count = 0;

    // Device under test
    forwarding_unit dut (.*);

    // Restore standard test conditions
    task automatic defaults;

        id_valid        = 1;
        id_illegal      = 0;

        id_rs1_addr     = 5'd1;
        id_rs2_addr     = 5'd2;

        id_rs1_required = 1;
        id_rs2_required = 1;

        id_rs1_data     = 32'd10;
        id_rs2_data     = 32'd20;

        ex_valid        = 1;
        ex_illegal      = 0;
        ex_reg_write    = 1;

        ex_rd_addr      = 5'd3;

        ex_result_ready = 1;
        ex_wb_data      = 32'd100;

    endtask

    // Verify all seven output signals
    task automatic check_outputs (

        input logic exp_dep1,
        input logic exp_dep2,

        input logic exp_fwd1,
        input logic exp_fwd2,

        input logic exp_stall,

        input logic [31:0] exp_data1,
        input logic [31:0] exp_data2,

        input string test_name

    );

        #10;

        if (

            (rs1_dependency === exp_dep1) &&
            (rs2_dependency === exp_dep2) &&

            (forward_rs1 === exp_fwd1) &&
            (forward_rs2 === exp_fwd2) &&

            (dependency_stall === exp_stall) &&

            (rs1_forwarded_data === exp_data1) &&
            (rs2_forwarded_data === exp_data2)

        ) begin

            pass_count++;

            $display(
                "PASS: %s DEP=%b%b FWD=%b%b STALL=%b",
                test_name,
                rs1_dependency,
                rs2_dependency,
                forward_rs1,
                forward_rs2,
                dependency_stall
            );

            $display(
                "      RS1=%h RS2=%h",
                rs1_forwarded_data,
                rs2_forwarded_data
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

            $display(
                "Expected DEP=%b%b FWD=%b%b STALL=%b",
                exp_dep1, exp_dep2,
                exp_fwd1, exp_fwd2,
                exp_stall
            );

            $display(
                "Actual   DEP=%b%b FWD=%b%b STALL=%b",
                rs1_dependency,
                rs2_dependency,
                forward_rs1,
                forward_rs2,
                dependency_stall
            );

            $display(
                "RS1 Expected=%h Actual=%h",
                exp_data1,
                rs1_forwarded_data
            );

            $display(
                "RS2 Expected=%h Actual=%h",
                exp_data2,
                rs2_forwarded_data
            );

        end

    endtask

    initial begin

        // =============================
        // Basic forwarding tests
        // =============================

        // Test 1: No dependency
        defaults();

        check_outputs(
            0,0,0,0,0,10,20,
            "NO_DEPENDENCY"
        );

        // Test 2: RS1 forwarding
        defaults();
        ex_rd_addr = 1;

        check_outputs(
            1,0,1,0,0,100,20,
            "RS1_FORWARDING"
        );

        // Test 3: RS2 forwarding
        defaults();
        ex_rd_addr = 2;

        check_outputs(
            0,1,0,1,0,10,100,
            "RS2_FORWARDING"
        );

        // Test 4: Both operands depend on x1
        defaults();
        id_rs2_addr = 1;
        ex_rd_addr  = 1;

        check_outputs(
            1,1,1,1,0,100,100,
            "DUAL_OPERAND_FORWARDING"
        );

        // =============================
        // Producer validity tests
        // =============================

        // Test 5: Register write disabled
        defaults();
        ex_rd_addr   = 1;
        ex_reg_write = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "WRITE_DISABLED"
        );

        // Test 6: Invalid producer
        defaults();
        ex_rd_addr = 1;
        ex_valid   = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "INVALID_PRODUCER"
        );

        // Test 7: Illegal producer
        defaults();
        ex_rd_addr = 1;
        ex_illegal = 1;

        check_outputs(
            0,0,0,0,0,10,20,
            "ILLEGAL_PRODUCER"
        );

        // Test 8: Invalid consumer
        defaults();
        ex_rd_addr = 1;
        id_valid   = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "INVALID_CONSUMER"
        );

        // Test 9: Illegal consumer
        defaults();
        ex_rd_addr = 1;
        id_illegal = 1;

        check_outputs(
            0,0,0,0,0,10,20,
            "ILLEGAL_CONSUMER"
        );

        // =============================
        // x0 protection tests
        // =============================

        // Test 10: Destination x0
        defaults();
        ex_rd_addr = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "DESTINATION_X0"
        );

        // Test 11: RS1 x0
        defaults();
        id_rs1_addr = 0;
        id_rs1_data = 32'hFFFFFFFF;
        ex_rd_addr  = 0;

        check_outputs(
            0,0,0,0,0,0,20,
            "RS1_X0_PROTECTION"
        );

        // Test 12: RS2 x0
        defaults();
        id_rs2_addr = 0;
        id_rs2_data = 32'hFFFFFFFF;
        ex_rd_addr  = 0;

        check_outputs(
            0,0,0,0,0,10,0,
            "RS2_X0_PROTECTION"
        );

        // Test 13: Both sources x0
        defaults();
        id_rs1_addr = 0;
        id_rs2_addr = 0;
        ex_rd_addr  = 0;

        check_outputs(
            0,0,0,0,0,0,0,
            "BOTH_SOURCES_X0"
        );

        // =============================
        // Resource awareness tests
        // =============================

        // Test 14: RS1 not required
        defaults();
        ex_rd_addr      = 1;
        id_rs1_required = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "UNUSED_RS1"
        );

        // Test 15: RS2 not required
        defaults();
        ex_rd_addr      = 2;
        id_rs2_required = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "UNUSED_RS2"
        );

        // Test 16: Both operands unused
        defaults();
        id_rs2_addr     = 1;
        ex_rd_addr      = 1;
        id_rs1_required = 0;
        id_rs2_required = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "BOTH_OPERANDS_UNUSED"
        );

        // Test 17: Only RS1 required
        defaults();
        id_rs2_addr     = 1;
        ex_rd_addr      = 1;
        id_rs2_required = 0;

        check_outputs(
            1,0,1,0,0,100,20,
            "ONLY_RS1_REQUIRED"
        );

        // Test 18: Only RS2 required
        defaults();
        id_rs2_addr     = 1;
        ex_rd_addr      = 1;
        id_rs1_required = 0;

        check_outputs(
            0,1,0,1,0,10,100,
            "ONLY_RS2_REQUIRED"
        );

        // =============================
        // Result readiness tests
        // =============================

        // Test 19: RS1 result unavailable
        defaults();
        ex_rd_addr      = 1;
        ex_result_ready = 0;

        check_outputs(
            1,0,0,0,1,10,20,
            "RS1_RESULT_NOT_READY"
        );

        // Test 20: RS2 result unavailable
        defaults();
        ex_rd_addr      = 2;
        ex_result_ready = 0;

        check_outputs(
            0,1,0,0,1,10,20,
            "RS2_RESULT_NOT_READY"
        );

        // Test 21: Both results unavailable
        defaults();
        id_rs2_addr     = 1;
        ex_rd_addr      = 1;
        ex_result_ready = 0;

        check_outputs(
            1,1,0,0,1,10,20,
            "DUAL_DEPENDENCY_STALL"
        );

        // Test 22: Result becomes ready
        ex_result_ready = 1;

        check_outputs(
            1,1,1,1,0,100,100,
            "RECOVERY_WHEN_RESULT_READY"
        );

        // Test 23: Unavailable unrelated result
        defaults();
        ex_result_ready = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "NO_DEPENDENCY_NOT_READY"
        );

        // Test 24: Unused source not ready
        defaults();
        ex_rd_addr      = 2;
        ex_result_ready = 0;
        id_rs2_required = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "NO_FALSE_STALL_UNUSED_RS2"
        );

        // Test 25: Invalid producer not ready
        defaults();
        ex_rd_addr      = 1;
        ex_result_ready = 0;
        ex_valid        = 0;

        check_outputs(
            0,0,0,0,0,10,20,
            "INVALID_PRODUCER_NO_STALL"
        );

        // =============================
        // Representative writeback values
        // =============================

        // Test 26: ALU result
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 32'd30;

        check_outputs(
            1,0,1,0,0,30,20,
            "ALU_RESULT_FORWARDING"
        );

        // Test 27: Load result
        defaults();
        ex_rd_addr = 2;
        ex_wb_data = 32'h12345678;

        check_outputs(
            0,1,0,1,0,10,32'h12345678,
            "LOAD_RESULT_FORWARDING"
        );

        // Test 28: LUI result
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 32'hABCDE000;

        check_outputs(
            1,0,1,0,0,32'hABCDE000,20,
            "LUI_RESULT_FORWARDING"
        );

        // Test 29: Jump link address
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 32'h00000104;

        check_outputs(
            1,0,1,0,0,32'h00000104,20,
            "JUMP_LINK_FORWARDING"
        );

        // Test 30: Store-data operand
        defaults();
        ex_rd_addr = 2;
        ex_wb_data = 32'hDEADBEEF;

        check_outputs(
            0,1,0,1,0,10,32'hDEADBEEF,
            "STORE_DATA_FORWARDING"
        );

        // =============================
        // Boundary tests
        // =============================

        // Test 31: Maximum register index
        defaults();
        id_rs1_addr = 31;
        ex_rd_addr  = 31;

        check_outputs(
            1,0,1,0,0,100,20,
            "REGISTER_X31"
        );

        // Test 32: All-one result
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 32'hFFFFFFFF;

        check_outputs(
            1,0,1,0,0,32'hFFFFFFFF,20,
            "ALL_ONES_RESULT"
        );

        // Test 33: Zero result
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 0;

        check_outputs(
            1,0,1,0,0,0,20,
            "ZERO_RESULT"
        );

        // Test 34: Signed minimum value
        defaults();
        ex_rd_addr = 2;
        ex_wb_data = 32'h80000000;

        check_outputs(
            0,1,0,1,0,10,32'h80000000,
            "SIGNED_MINIMUM_RESULT"
        );

        // Test 35: Forwarded value equals RF data
        defaults();
        ex_rd_addr = 1;
        ex_wb_data = 10;

        check_outputs(
            1,0,1,0,0,10,20,
            "REDUNDANT_VALUE_FORWARDING"
        );

        // Test 36: Dependency disappears
        ex_rd_addr = 3;

        check_outputs(
            0,0,0,0,0,10,20,
            "DEPENDENCY_REMOVED"
        );

        // =============================
        // Exhaustive register comparisons
        // =============================

        // Test every nonzero register
        // independently on both source ports.
        for (int i = 1; i < 32; i++) begin

            defaults();

            id_rs1_addr = i[4:0];
            id_rs2_addr = 0;
            ex_rd_addr  = i[4:0];

            ex_wb_data = 32'h1000 + i;

            check_outputs(
                1,0,1,0,0,
                32'h1000 + i,
                0,
                $sformatf("RS1_REGISTER_X%0d", i)
            );

            defaults();

            id_rs1_addr = 0;
            id_rs2_addr = i[4:0];
            ex_rd_addr  = i[4:0];

            ex_wb_data = 32'h2000 + i;

            check_outputs(
                0,1,0,1,0,
                0,
                32'h2000 + i,
                $sformatf("RS2_REGISTER_X%0d", i)
            );

        end

        // =============================
        // Final verification report
        // =============================

        $display("================================");
        $display(" FORWARDING UNIT VERIFICATION");
        $display("================================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Forwarding verification failed");

        $finish;

    end

endmodule

