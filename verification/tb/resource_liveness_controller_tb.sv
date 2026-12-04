
`timescale 1ns/1ps

module resource_liveness_controller_tb;

    logic rst_n;

    logic id_valid;
    logic id_illegal;
    logic id_advance;

    logic id_ex_stall;
    logic id_ex_flush;

    logic [8:0] id_resource_mask;

    logic ex_valid;
    logic ex_illegal;
    logic ex_done;

    logic [8:0] ex_resource_mask;
    logic [8:0] pending_resource_mask;
    logic [8:0] mandatory_update_mask;

    logic id_update_allowed;

    logic [8:0] id_update_mask;
    logic [8:0] ex_active_mask;

    logic ex_busy;

    logic [8:0] mandatory_mask;
    logic [8:0] resource_live_mask;

    int pass_count = 0;
    int fail_count = 0;

    localparam logic [8:0] NONE =
        9'b000000000;

    localparam logic [8:0] MASK_ADD =
        9'b110011000;

    localparam logic [8:0] MASK_ADDI =
        9'b101011000;

    localparam logic [8:0] MASK_LOAD =
        9'b101011010;

    localparam logic [8:0] MASK_STORE =
        9'b111001011;

    localparam logic [8:0] MASK_BRANCH =
        9'b111100100;

    localparam logic [8:0] MASK_LUI =
        9'b001010000;

    localparam logic [8:0] MASK_MEM =
        9'b000000010;

    localparam logic [8:0] MASK_PC =
        9'b000100000;

    localparam logic [8:0] ALL =
        9'b111111111;

    resource_liveness_controller dut (.*);

    // =====================================
    // DEFAULT PIPELINE STATE
    // =====================================

    task automatic defaults();

        rst_n = 1;

        id_valid   = 1;
        id_illegal = 0;
        id_advance = 1;

        id_ex_stall = 0;
        id_ex_flush = 0;

        id_resource_mask = MASK_ADD;

        ex_valid   = 1;
        ex_illegal = 0;
        ex_done    = 1;

        ex_resource_mask = MASK_STORE;

        pending_resource_mask  = NONE;
        mandatory_update_mask = NONE;

    endtask

    // =====================================
    // SELF-CHECKING TASK
    // =====================================

    task automatic check (

        input logic expected_allowed,

        input logic [8:0] expected_id,
        input logic [8:0] expected_ex,

        input logic expected_busy,

        input logic [8:0] expected_mandatory,

        input string test_name

    );

        logic [8:0] expected_live;

        expected_live =

            expected_id |
            expected_ex |
            expected_mandatory;

        #10;

        if (

            (id_update_allowed ===
                expected_allowed) &&

            (id_update_mask ===
                expected_id) &&

            (ex_active_mask ===
                expected_ex) &&

            (ex_busy ===
                expected_busy) &&

            (mandatory_mask ===
                expected_mandatory) &&

            (resource_live_mask ===
                expected_live)

        ) begin

            pass_count++;

            $display(
                "PASS: %-30s ID=%09b EX=%09b BUSY=%b",
                test_name,
                id_update_mask,
                ex_active_mask,
                ex_busy
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

            $display(
                "Expected: ID=%09b EX=%09b BUSY=%b",
                expected_id,
                expected_ex,
                expected_busy
            );

            $display(
                "Actual  : ID=%09b EX=%09b BUSY=%b",
                id_update_mask,
                ex_active_mask,
                ex_busy
            );

        end

    endtask

    // =====================================
    // VERIFICATION
    // =====================================

    initial begin

        $display("==============================");
        $display(" RESOURCE LIVENESS VERIFICATION");
        $display("==============================");

        // T01: Normal pipeline advancement

        defaults();

        check(
            1, MASK_ADD, MASK_STORE,
            0, NONE, "T01_NORMAL_ADVANCE"
        );

        // T02: Invalid ID instruction

        defaults();
        id_valid = 0;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T02_INVALID_ID"
        );

        // T03: Illegal ID instruction

        defaults();
        id_illegal = 1;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T03_ILLEGAL_ID"
        );

        // T04: Advancement not authorized

        defaults();
        id_advance = 0;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T04_NO_ADVANCE"
        );

        // T05: Pipeline stall

        defaults();
        id_ex_stall = 1;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T05_PIPELINE_STALL"
        );

        // T06: Pipeline flush

        defaults();
        id_ex_flush = 1;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T06_PIPELINE_FLUSH"
        );

        // T07: Stall and flush together

        defaults();
        id_ex_stall = 1;
        id_ex_flush = 1;

        check(
            0, NONE, MASK_STORE,
            0, NONE, "T07_STALL_AND_FLUSH"
        );

        // T08: Valid NOP in ID

        defaults();
        id_resource_mask = NONE;

        check(
            1, NONE, MASK_STORE,
            0, NONE, "T08_NOP_WITH_OLDER_STORE"
        );

        // T09: Invalid EX instruction

        defaults();
        ex_valid = 0;

        check(
            1, MASK_ADD, NONE,
            0, NONE, "T09_INVALID_EX"
        );

        // T10: Illegal EX instruction

        defaults();
        ex_illegal = 1;

        check(
            1, MASK_ADD, NONE,
            0, NONE, "T10_ILLEGAL_EX"
        );

        // T11: EX operation incomplete

        defaults();
        ex_done = 0;
        id_advance = 0;
        id_ex_stall = 1;

        check(
            0, NONE, MASK_STORE,
            1, NONE, "T11_EX_BUSY"
        );

        // T12: EX completion cycle

        defaults();
        ex_done = 1;

        check(
            1, MASK_ADD, MASK_STORE,
            0, NONE, "T12_EX_COMPLETION"
        );

        // T13: Pending memory transaction

        defaults();
        ex_valid = 0;
        pending_resource_mask = MASK_MEM;
        id_advance = 0;

        check(
            0, NONE, MASK_MEM,
            1, NONE, "T13_PENDING_MEMORY"
        );

        // T14: Pending operation during flush

        defaults();
        ex_valid = 0;
        id_ex_flush = 1;
        pending_resource_mask = MASK_MEM;

        check(
            0, NONE, MASK_MEM,
            1, NONE, "T14_PENDING_DURING_FLUSH"
        );

        // T15: Pending operation during stall

        defaults();
        ex_valid = 0;
        id_ex_stall = 1;
        pending_resource_mask = MASK_MEM;

        check(
            0, NONE, MASK_MEM,
            1, NONE, "T15_PENDING_DURING_STALL"
        );

        // T16: Combine EX and pending masks

        defaults();
        ex_resource_mask = MASK_BRANCH;
        pending_resource_mask = MASK_MEM;
        id_advance = 0;

        check(
            0, NONE, MASK_BRANCH | MASK_MEM,
            1, NONE, "T16_COMBINED_EX_PENDING"
        );

        // T17: Mandatory update during stall

        defaults();
        id_ex_stall = 1;
        mandatory_update_mask = MASK_PC;

        check(
            0, NONE, MASK_STORE,
            0, MASK_PC, "T17_MANDATORY_STALL"
        );

        // T18: Mandatory update during flush

        defaults();
        id_ex_flush = 1;
        mandatory_update_mask = MASK_PC;

        check(
            0, NONE, MASK_STORE,
            0, MASK_PC, "T18_MANDATORY_FLUSH"
        );

        // T19: Mandatory update with invalid ID

        defaults();
        id_valid = 0;
        mandatory_update_mask = MASK_PC;

        check(
            0, NONE, MASK_STORE,
            0, MASK_PC, "T19_MANDATORY_INVALID"
        );

        // T20: Reset overrides all masks

        defaults();
        rst_n = 0;
        pending_resource_mask = ALL;
        mandatory_update_mask = ALL;
        ex_done = 0;

        check(
            0, NONE, NONE,
            0, NONE, "T20_RESET_OVERRIDE"
        );

        // T21: Recovery after reset

        defaults();

        check(
            1, MASK_ADD, MASK_STORE,
            0, NONE, "T21_RESET_RECOVERY"
        );

        // T22: All resource bits enabled

        defaults();
        id_resource_mask = ALL;
        ex_resource_mask = ALL;

        check(
            1, ALL, ALL,
            0, NONE, "T22_ALL_RESOURCES"
        );

        // T23: All resource bits disabled

        defaults();
        id_resource_mask = NONE;
        ex_resource_mask = NONE;

        check(
            1, NONE, NONE,
            0, NONE, "T23_NO_RESOURCES"
        );

        // T24: Younger LUI, older load

        defaults();
        id_resource_mask = MASK_LUI;
        ex_resource_mask = MASK_LOAD;

        check(
            1, MASK_LUI, MASK_LOAD,
            0, NONE, "T24_LUI_WITH_OLDER_LOAD"
        );

        // T25: Younger ADDI, older branch

        defaults();
        id_resource_mask = MASK_ADDI;
        ex_resource_mask = MASK_BRANCH;
        id_ex_flush = 1;

        check(
            0, NONE, MASK_BRANCH,
            0, NONE, "T25_BRANCH_REDIRECT"
        );

        // =====================================
        // EXHAUSTIVE ID AUTHORIZATION TEST
        // 2^6 = 64 combinations
        // =====================================

        for (int i = 0; i < 64; i++) begin

            defaults();

            rst_n       = i[5];
            id_valid    = i[4];
            id_illegal  = i[3];
            id_advance  = i[2];
            id_ex_stall = i[1];
            id_ex_flush = i[0];

            // Only binary 110100 (52)
            // authorizes an ID update.

            check(

                (i == 52),

                (i == 52) ? MASK_ADD : NONE,

                i[5] ? MASK_STORE : NONE,

                0,

                NONE,

                $sformatf("ID_CONTROL_COMBO_%0d", i)

            );

        end

        // =====================================
        // INDIVIDUAL RESOURCE BIT VERIFICATION
        // =====================================

        for (int i = 0; i < 9; i++) begin

            defaults();

            id_resource_mask = 9'b1 << i;
            ex_resource_mask = NONE;

            check(
                1, 9'b1 << i, NONE,
                0, NONE,
                $sformatf("ID_RESOURCE_BIT_%0d", i)
            );

        end

        for (int i = 0; i < 9; i++) begin

            defaults();

            id_resource_mask = NONE;
            ex_resource_mask = 9'b1 << i;

            check(
                1, NONE, 9'b1 << i,
                0, NONE,
                $sformatf("EX_RESOURCE_BIT_%0d", i)
            );

        end

        // =====================================
        // VERIFICATION SUMMARY
        // =====================================

        $display("==============================");
        $display(" RESOURCE LIVENESS SUMMARY");
        $display("==============================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("==============================");

        if (fail_count != 0)

            $fatal(
                1,
                "RESOURCE LIVENESS VERIFICATION FAILED"
            );

        $display(
            "RESOURCE LIVENESS VERIFICATION PASSED"
        );

        $finish;

    end

    initial begin

        #10000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

