`timescale 1ns/1ps

module riscv_random_power_item_tb;

    import uvm_pkg::*;

    import riscv_uvm_pkg::*;

    logic clk = 1'b0;

    riscv_uvm_if vif(clk);



    localparam int NUM_TRANSACTIONS = 10000;


    riscv_random_power_item item;

    riscv_random_power_item copied_item;

    riscv_control_item control;


    int unsigned seed = 2026;

    int unsigned passed = 0;

    int unsigned failed = 0;


    int unsigned operation_hits[3];

    int unsigned transition_hits[3][3];

    int unsigned duration_hits[3][31];


    int unsigned total_cycles = 0;

    int unsigned operation_cycles[3];


    int previous_operation = -1;

    int current_operation;


    int unique_operations = 0;

    int unique_transitions = 0;

    int unique_durations = 0;


    int fd;


    // =====================================
    // Verification helper
    // =====================================

    task automatic check_result(
        input logic condition,
        input string message
    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            $error("CHECK FAILED: %s", message);

        end

    endtask


    // =====================================
    // Main verification
    // =====================================

    initial begin

        if ($value$plusargs("SEED=%d", seed))

            $display("Random power seed: %0d", seed);


        item = new("item");

        copied_item = new("copied_item");


        item.srandom(seed);


        repeat (NUM_TRANSACTIONS) begin

            if (!item.randomize())

                $fatal(
                    1,
                    "Power transaction randomization failed"
                );


            current_operation = int'(item.operation);


            if (current_operation < 0 ||
                current_operation > 2)

                $fatal(1, "Invalid operation index");


            if (item.duration_cycles < 1 ||
                item.duration_cycles > 30)

                $fatal(1, "Invalid duration index");


            control = item.to_control_item();


            copied_item.copy(item);


            // ---------------------------------
            // 12 checks per transaction
            // ---------------------------------

            check_result(
                item.is_valid(),
                "Invalid randomized transaction"
            );

            check_result(
                item.get_reset_n() == 1'b1,
                "Unexpected reset request"
            );

            check_result(
                item.get_halt_req() ==
                    (item.operation != PWR_RUN),
                "Incorrect halt mapping"
            );

            check_result(
                item.get_test_en() ==
                    (item.operation == PWR_TEST_BYPASS),
                "Incorrect test mapping"
            );

            check_result(
                !item.get_test_en() ||
                    item.get_halt_req(),
                "Test bypass requested without halt"
            );

            check_result(
                control != null,
                "Control transaction missing"
            );

            check_result(
                control.duration_cycles ==
                    item.duration_cycles,
                "Converted duration mismatch"
            );


            case (item.operation)

                PWR_RUN:

                    check_result(
                        control.operation == CTRL_RUN,
                        "RUN conversion mismatch"
                    );


                PWR_HALT:

                    check_result(
                        control.operation == CTRL_HALT,
                        "HALT conversion mismatch"
                    );


                PWR_TEST_BYPASS:

                    check_result(
                        control.operation == CTRL_TEST_BYPASS,
                        "BYPASS conversion mismatch"
                    );

            endcase


            check_result(
                copied_item.operation == item.operation,
                "Copied operation mismatch"
            );

            check_result(
                copied_item.duration_cycles ==
                    item.duration_cycles,
                "Copied duration mismatch"
            );

            check_result(
                copied_item.is_valid(),
                "Copied transaction invalid"
            );

            check_result(
                copied_item.convert2string() ==
                    item.convert2string(),
                "Copied transaction report mismatch"
            );


            // ---------------------------------
            // Collect operation statistics
            // ---------------------------------

            operation_hits[current_operation]++;

            duration_hits[current_operation]
                         [item.duration_cycles]++;


            total_cycles += item.duration_cycles;

            operation_cycles[current_operation] +=
                item.duration_cycles;


            if (previous_operation >= 0)

                transition_hits[previous_operation]
                               [current_operation]++;


            previous_operation = current_operation;

        end


        // =====================================
        // Operation coverage: 3 checks
        // =====================================

        for (int i = 0; i < 3; i++) begin

            check_result(
                operation_hits[i] > 0,
                $sformatf(
                    "Operation %0d not generated",
                    i
                )
            );

            if (operation_hits[i] > 0)

                unique_operations++;

        end


        // =====================================
        // Transition coverage: 9 checks
        // =====================================

        for (int i = 0; i < 3; i++) begin

            for (int j = 0; j < 3; j++) begin

                check_result(
                    transition_hits[i][j] > 0,
                    $sformatf(
                        "Transition %0d -> %0d missing",
                        i, j
                    )
                );

                if (transition_hits[i][j] > 0)

                    unique_transitions++;

            end

        end


        // =====================================
        // Duration coverage: 65 checks
        // =====================================

        for (int i = 0; i < 3; i++) begin

            int max_duration;


            case (i)

                0: max_duration = 20;

                1: max_duration = 30;

                2: max_duration = 15;

            endcase


            for (int d = 1; d <= max_duration; d++) begin

                check_result(
                    duration_hits[i][d] > 0,
                    $sformatf(
                        "Missing duration op=%0d cycles=%0d",
                        i, d
                    )
                );

                if (duration_hits[i][d] > 0)

                    unique_durations++;

            end

        end


        // =====================================
        // Distribution checks: 3 checks
        // Allow +/- 5 percentage points.
        // =====================================

        check_result(
            operation_hits[0] >= 4500 &&
            operation_hits[0] <= 5500,
            "RUN distribution outside tolerance"
        );

        check_result(
            operation_hits[1] >= 2500 &&
            operation_hits[1] <= 3500,
            "HALT distribution outside tolerance"
        );

        check_result(
            operation_hits[2] >= 1500 &&
            operation_hits[2] <= 2500,
            "BYPASS distribution outside tolerance"
        );


        // =====================================
        // Final accounting: 4 checks
        // =====================================

        check_result(
            operation_hits[0] +
            operation_hits[1] +
            operation_hits[2] == NUM_TRANSACTIONS,
            "Transaction accounting mismatch"
        );

        check_result(
            operation_cycles[0] +
            operation_cycles[1] +
            operation_cycles[2] == total_cycles,
            "Cycle accounting mismatch"
        );

        check_result(
            unique_transitions == 9,
            "Transition coverage incomplete"
        );

        check_result(
            unique_durations == 65,
            "Duration coverage incomplete"
        );


        // =====================================
        // Save results
        // =====================================

        fd = $fopen(
            "../reports/uvm/results/uvm_stage7d1.csv",
            "w"
        );


        if (fd == 0)

            $fatal(1, "Cannot create results CSV");


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Seed,%0d", seed);

        $fdisplay(fd, "Transactions,%0d",
            NUM_TRANSACTIONS);

        $fdisplay(fd, "Run_Transactions,%0d",
            operation_hits[0]);

        $fdisplay(fd, "Halt_Transactions,%0d",
            operation_hits[1]);

        $fdisplay(fd, "Bypass_Transactions,%0d",
            operation_hits[2]);

        $fdisplay(fd, "Total_Requested_Cycles,%0d",
            total_cycles);

        $fdisplay(fd, "Run_Cycles,%0d",
            operation_cycles[0]);

        $fdisplay(fd, "Halt_Cycles,%0d",
            operation_cycles[1]);

        $fdisplay(fd, "Bypass_Cycles,%0d",
            operation_cycles[2]);

        $fdisplay(fd, "Operation_Bins,%0d",
            unique_operations);

        $fdisplay(fd, "Transition_Bins,%0d",
            unique_transitions);

        $fdisplay(fd, "Duration_Bins,%0d",
            unique_durations);

        $fdisplay(fd, "Operation_Coverage,%0.2f",
            100.0 * unique_operations / 3);

        $fdisplay(fd, "Transition_Coverage,%0.2f",
            100.0 * unique_transitions / 9);

        $fdisplay(fd, "Duration_Coverage,%0.2f",
            100.0 * unique_durations / 65);

        $fdisplay(fd, "Total_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Passed,%0d", passed);

        $fdisplay(fd, "Failed,%0d", failed);


        for (int i = 0; i < 3; i++) begin

            for (int j = 0; j < 3; j++) begin

                $fdisplay(
                    fd,
                    "Transition_%0d_%0d,%0d",
                    i, j,
                    transition_hits[i][j]
                );

            end

        end


        $fclose(fd);


        // =====================================
        // Terminal summary
        // =====================================

        $display("====================================");

        $display(" UVM STAGE 7D.1 RESULTS");

        $display("====================================");

        $display("Transactions        : %0d",
            NUM_TRANSACTIONS);

        $display("RUN transactions    : %0d",
            operation_hits[0]);

        $display("HALT transactions   : %0d",
            operation_hits[1]);

        $display("BYPASS transactions : %0d",
            operation_hits[2]);

        $display("Requested cycles    : %0d",
            total_cycles);

        $display("Operation bins      : %0d/3",
            unique_operations);

        $display("Transition bins     : %0d/9",
            unique_transitions);

        $display("Duration bins       : %0d/65",
            unique_durations);

        $display("Total checks        : %0d",
            passed + failed);

        $display("Passed              : %0d",
            passed);

        $display("Failed              : %0d",
            failed);


        if (failed != 0)

            $fatal(
                1,
                "UVM STAGE 7D.1 VERIFICATION FAILED"
            );


        $display(
            "UVM STAGE 7D.1 VERIFICATION PASSED"
        );


        $finish;

    end

endmodule
