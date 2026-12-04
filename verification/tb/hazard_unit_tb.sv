
`timescale 1ns/1ps

module hazard_unit_tb;

    logic id_valid;
    logic ex_valid;
    logic ex_ready;

    logic dependency_stall;
    logic ex_redirect_valid;
    logic ex_fault;

    logic fetch_ready;
    logic halt_req;

    logic pc_stall;

    logic if_id_stall;
    logic if_id_flush;

    logic id_ex_stall;
    logic id_ex_flush;

    logic redirect_accept;
    logic ex_commit;

    logic id_advance;
    logic fetch_accept;

    logic fault_accept;
    logic pipeline_stall;

    int pass_count = 0;
    int fail_count = 0;

    hazard_unit dut (.*);

    // Output packing order:
    //
    // [10] pc_stall
    // [9]  if_id_stall
    // [8]  if_id_flush
    // [7]  id_ex_stall
    // [6]  id_ex_flush
    // [5]  redirect_accept
    // [4]  ex_commit
    // [3]  id_advance
    // [2]  fetch_accept
    // [1]  fault_accept
    // [0]  pipeline_stall

    logic [10:0] actual_outputs;

    assign actual_outputs = {

        pc_stall,

        if_id_stall,
        if_id_flush,

        id_ex_stall,
        id_ex_flush,

        redirect_accept,
        ex_commit,

        id_advance,
        fetch_accept,

        fault_accept,
        pipeline_stall

    };

    // Standard operating conditions
    task automatic defaults;

        id_valid          = 1;
        ex_valid          = 1;
        ex_ready          = 1;

        dependency_stall  = 0;
        ex_redirect_valid = 0;
        ex_fault          = 0;

        fetch_ready       = 1;
        halt_req          = 0;

    endtask

    // Check all eleven outputs
    task automatic check_outputs (

        input logic [10:0] expected,
        input string test_name

    );

        #10;

        if (actual_outputs === expected) begin

            pass_count++;

            $display(
                "PASS: %s OUT=%011b",
                test_name,
                actual_outputs
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%011b Actual=%011b",
                test_name,
                expected,
                actual_outputs
            );

        end

    endtask

    // Reference model using independent
    // control equations.
    function automatic logic [10:0]
        reference_model(input logic [7:0] v);

        logic iv, ev, er;
        logic dep, red, fault;
        logic fr, halt;

        logic accept_fault;
        logic hold_ex;
        logic accept_redirect;
        logic raw_wait;
        logic fetch_wait;
        logic normal;
        logic commit_ok;

        begin

            {
                iv, ev, er,
                dep, red, fault,
                fr, halt
            } = v;

            accept_fault =
                !halt && ev && fault;

            hold_ex =
                !halt &&
                !accept_fault &&
                ev && !er;

            accept_redirect =
                !halt &&
                !accept_fault &&
                !hold_ex &&
                ev && red;

            raw_wait =
                !halt &&
                !accept_fault &&
                !hold_ex &&
                !accept_redirect &&
                iv && dep;

            fetch_wait =
                !halt &&
                !accept_fault &&
                !hold_ex &&
                !accept_redirect &&
                !raw_wait &&
                !fr;

            normal =
                !(halt ||
                  accept_fault ||
                  hold_ex ||
                  accept_redirect ||
                  raw_wait ||
                  fetch_wait);

            commit_ok =
                ev && !halt &&
                !accept_fault &&
                !hold_ex;

            reference_model = {

                // PC stall
                (halt || accept_fault ||
                 hold_ex || raw_wait ||
                 fetch_wait),

                // IF/ID stall
                (halt || hold_ex || raw_wait),

                // IF/ID flush
                (accept_fault ||
                 accept_redirect ||
                 fetch_wait),

                // ID/EX stall
                (halt || hold_ex),

                // ID/EX flush
                (accept_fault ||
                 accept_redirect ||
                 raw_wait),

                // Redirect accept
                accept_redirect,

                // EX commit
                commit_ok,

                // ID advance
                (iv && (normal || fetch_wait)),

                // Fetch accept
                normal,

                // Fault accept
                accept_fault,

                // Pipeline stall
                (halt || accept_fault ||
                 hold_ex || raw_wait ||
                 fetch_wait)

            };

        end

    endfunction

    initial begin

        // =============================
        // Directed tests
        // =============================

        // Test 1
        defaults();
        check_outputs(
            11'b00000011100,
            "NORMAL_OPERATION"
        );

        // Test 2
        defaults();
        id_valid = 0;
        check_outputs(
            11'b00000010100,
            "ID_BUBBLE"
        );

        // Test 3
        defaults();
        ex_valid = 0;
        check_outputs(
            11'b00000001100,
            "EX_BUBBLE"
        );

        // Test 4
        defaults();
        id_valid = 0;
        ex_valid = 0;
        check_outputs(
            11'b00000000100,
            "EMPTY_PIPELINE"
        );

        // Test 5
        defaults();
        ex_ready = 0;
        check_outputs(
            11'b11010000001,
            "EX_BACKPRESSURE"
        );

        // Test 6
        defaults();
        ex_ready = 0;
        dependency_stall = 1;
        check_outputs(
            11'b11010000001,
            "EX_WAIT_WITH_RAW"
        );

        // Test 7
        defaults();
        dependency_stall = 1;
        check_outputs(
            11'b11001010001,
            "RAW_BUBBLE_INSERTION"
        );

        // Test 8
        defaults();
        id_valid = 0;
        dependency_stall = 1;
        check_outputs(
            11'b00000010100,
            "INVALID_ID_NO_RAW_STALL"
        );

        // Test 9
        defaults();
        ex_redirect_valid = 1;
        check_outputs(
            11'b00101110000,
            "BRANCH_REDIRECT"
        );

        // Test 10
        defaults();
        ex_redirect_valid = 1;
        dependency_stall = 1;
        check_outputs(
            11'b00101110000,
            "REDIRECT_PRIORITY_OVER_RAW"
        );

        // Test 11
        defaults();
        ex_redirect_valid = 1;
        ex_ready = 0;
        check_outputs(
            11'b11010000001,
            "REDIRECT_WAITS_FOR_EX"
        );

        // Test 12
        ex_ready = 1;
        check_outputs(
            11'b00101110000,
            "REDIRECT_AFTER_EX_READY"
        );

        // Test 13
        defaults();
        ex_valid = 0;
        ex_redirect_valid = 1;
        check_outputs(
            11'b00000001100,
            "INVALID_EX_NO_REDIRECT"
        );

        // Test 14
        defaults();
        fetch_ready = 0;
        check_outputs(
            11'b10100011001,
            "FETCH_BACKPRESSURE"
        );

        // Test 15
        defaults();
        fetch_ready = 0;
        id_valid = 0;
        check_outputs(
            11'b10100010001,
            "FETCH_WAIT_EMPTY_ID"
        );

        // Test 16
        defaults();
        fetch_ready = 0;
        ex_redirect_valid = 1;
        check_outputs(
            11'b00101110000,
            "REDIRECT_OVER_FETCH_WAIT"
        );

        // Test 17
        defaults();
        fetch_ready = 0;
        dependency_stall = 1;
        check_outputs(
            11'b11001010001,
            "RAW_OVER_FETCH_WAIT"
        );

        // Test 18
        defaults();
        ex_fault = 1;
        check_outputs(
            11'b10101000011,
            "EXECUTION_FAULT"
        );

        // Test 19
        defaults();
        ex_fault = 1;
        ex_redirect_valid = 1;
        check_outputs(
            11'b10101000011,
            "FAULT_OVER_REDIRECT"
        );

        // Test 20
        defaults();
        ex_fault = 1;
        ex_ready = 0;
        check_outputs(
            11'b10101000011,
            "FAULT_OVER_EX_WAIT"
        );

        // Test 21
        defaults();
        ex_fault = 1;
        ex_valid = 0;
        check_outputs(
            11'b00000001100,
            "INVALID_EX_NO_FAULT"
        );

        // Test 22
        defaults();
        halt_req = 1;
        check_outputs(
            11'b11010000001,
            "PROCESSOR_HALT"
        );

        // Test 23
        defaults();
        halt_req = 1;
        ex_redirect_valid = 1;
        ex_fault = 1;
        dependency_stall = 1;
        ex_ready = 0;
        fetch_ready = 0;
        check_outputs(
            11'b11010000001,
            "HALT_HIGHEST_PRIORITY"
        );

        // Test 24
        defaults();
        check_outputs(
            11'b00000011100,
            "RECOVERY_AFTER_HALT"
        );

        // Test 25
        defaults();
        ex_valid = 0;
        ex_ready = 0;
        check_outputs(
            11'b00000001100,
            "EMPTY_EX_NOT_BLOCKED"
        );

        // Test 26
        defaults();
        ex_valid = 0;
        id_valid = 0;
        fetch_ready = 0;
        check_outputs(
            11'b10100000001,
            "EMPTY_PIPELINE_FETCH_WAIT"
        );

        // =============================
        // Exhaustive binary input tests
        // =============================

        for (int i = 0; i < 256; i++) begin

            {
                id_valid,
                ex_valid,
                ex_ready,

                dependency_stall,
                ex_redirect_valid,
                ex_fault,

                fetch_ready,
                halt_req

            } = i[7:0];

            check_outputs(

                reference_model(i[7:0]),

                $sformatf(
                    "EXHAUSTIVE_INPUT_%03d",
                    i
                )

            );

        end

        // =============================
        // Verification summary
        // =============================

        $display("================================");
        $display(" HAZARD UNIT VERIFICATION");
        $display("================================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Hazard verification failed");

        $finish;

    end

endmodule

