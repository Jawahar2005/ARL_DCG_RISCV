
`timescale 1ns/1ps

module rv32i_scoreboard_tb;

    import rv32i_reference_pkg::*;
    import rv32i_scoreboard_pkg::*;

    localparam int NUM_MODES = 5;

    localparam int EXPECTED_RETIRED = 253;

    localparam int EXPECTED_PACKETS = 1265;

    localparam int EXPECTED_FIELDS = 18975;

    // ==========================================
    // REUSE EXISTING VERIFIED REGRESSION
    // ==========================================

    rv32i_full_test_tb regression();

    // ==========================================
    // INDEPENDENT SCOREBOARD INSTANCES
    // ==========================================

    rv32i_scoreboard sb [0:NUM_MODES-1];

    rv32i_retire_t actual;

    bit initialized = 0;

    bit scoreboard_done = 0;

    int unsigned total_packets = 0;

    int unsigned total_matched = 0;

    int unsigned total_mismatched = 0;

    int unsigned total_fields = 0;

    int unsigned total_field_passed = 0;

    int unsigned total_field_failed = 0;

    int csv_fd;

    // ==========================================
    // INITIALIZE REFERENCE MODELS
    // ==========================================

    initial begin

        $display("====================================");
        $display(" INDEPENDENT RV32I SCOREBOARD");
        $display("====================================");

        for (int m = 0; m < NUM_MODES; m++) begin

            sb[m] = new(
                $sformatf("D%0d_SCOREBOARD", m)
            );

            sb[m].load_program(
                "../programs/hex/rv32i_full_test.hex"
            );

            sb[m].reset(32'h00000000);

        end

        initialized = 1;

    end

    // ==========================================
    // RETIREMENT MONITOR
    // ==========================================

    always @(posedge regression.clk) begin

        if (initialized) begin

            if (!regression.rst_n) begin

                for (int m = 0; m < NUM_MODES; m++)

                    sb[m].reset();

            end

            else if (!scoreboard_done) begin

                for (int m = 0; m < NUM_MODES; m++) begin

                    if (regression.fault_halted[m]
                        !== 1'b0)

                        $fatal(
                            1,
                            "D%0d unexpected processor fault",
                            m
                        );

                    if ($isunknown(
                        regression.trace[m].valid
                    ))

                        $fatal(
                            1,
                            "D%0d unknown retirement valid",
                            m
                        );

                    if (regression.trace[m].valid
                        === 1'b1) begin

                        // Both packed structures use
                        // the same field order and widths.

                        actual = rv32i_retire_t'(
                            regression.trace[m]
                        );

                        // Independent comparison.

                        if (!sb[m].compare_packet(actual))

                            $fatal(
                                1,
                                "D%0d architectural mismatch at order=%0d PC=%08h",
                                m,
                                actual.order,
                                actual.pc
                            );

                    end

                end

                // All five independent models must
                // reach the expected success instruction.

                if (sb[0].completed &&
                    sb[1].completed &&
                    sb[2].completed &&
                    sb[3].completed &&
                    sb[4].completed) begin

                    scoreboard_done = 1;

                    generate_report();

                end

            end

        end

    end

    // ==========================================
    // SCOREBOARD REPORT GENERATION
    // ==========================================

    task automatic generate_report();

        $display("====================================");
        $display(" PER-MODE SCOREBOARD RESULTS");
        $display("====================================");

        csv_fd = $fopen(
            "../reports/rtl_verification/rv32i_scoreboard_results.csv",
            "w"
        );

        if (csv_fd == 0)

            $fatal(
                1,
                "Cannot create scoreboard CSV"
            );

        $fdisplay(
            csv_fd,
            "Mode,Compared_Packets,Matched_Packets,Mismatched_Packets,Field_Checks,Field_Passed,Field_Failed,Reference_Retired,Status"
        );

        for (int m = 0; m < NUM_MODES; m++) begin

            sb[m].report();

            total_packets +=
                sb[m].packet_count;

            total_matched +=
                sb[m].matched_packets;

            total_mismatched +=
                sb[m].mismatched_packets;

            total_fields +=
                sb[m].field_checks;

            total_field_passed +=
                sb[m].field_passed;

            total_field_failed +=
                sb[m].field_failed;

            $fdisplay(
                csv_fd,
                "D%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%s",
                m,
                sb[m].packet_count,
                sb[m].matched_packets,
                sb[m].mismatched_packets,
                sb[m].field_checks,
                sb[m].field_passed,
                sb[m].field_failed,
                sb[m].model.retired_count,
                sb[m].final_state_ok()
                    ? "PASS" : "FAIL"
            );

        end

        $fdisplay(
            csv_fd,
            "TOTAL,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%s",
            total_packets,
            total_matched,
            total_mismatched,
            total_fields,
            total_field_passed,
            total_field_failed,
            total_packets,
            (
                total_packets == EXPECTED_PACKETS &&
                total_matched == EXPECTED_PACKETS &&
                total_mismatched == 0 &&
                total_fields == EXPECTED_FIELDS &&
                total_field_passed == EXPECTED_FIELDS &&
                total_field_failed == 0
            ) ? "PASS" : "FAIL"
        );

        $fclose(csv_fd);

        // ======================================
        // AGGREGATE REPORT
        // ======================================

        $display("====================================");
        $display(" INDEPENDENT SCOREBOARD SUMMARY");
        $display("====================================");

        $display(
            "Total compared packets   : %0d",
            total_packets
        );

        $display(
            "Total matched packets    : %0d",
            total_matched
        );

        $display(
            "Total mismatched packets : %0d",
            total_mismatched
        );

        $display(
            "Total field checks       : %0d",
            total_fields
        );

        $display(
            "Total field passed       : %0d",
            total_field_passed
        );

        $display(
            "Total field failed       : %0d",
            total_field_failed
        );

        // ======================================
        // FINAL SCOREBOARD VALIDATION
        // ======================================

        for (int m = 0; m < NUM_MODES; m++) begin

            if (!sb[m].final_state_ok())

                $fatal(
                    1,
                    "D%0d scoreboard final state failed",
                    m
                );

        end

        if (total_packets != EXPECTED_PACKETS)

            $fatal(
                1,
                "Unexpected retirement packet count"
            );

        if (total_matched != EXPECTED_PACKETS ||
            total_mismatched != 0)

            $fatal(
                1,
                "Retirement packet equivalence failed"
            );

        if (total_fields != EXPECTED_FIELDS ||
            total_field_passed != EXPECTED_FIELDS ||
            total_field_failed != 0)

            $fatal(
                1,
                "Architectural field comparison failed"
            );

        $display(
            "INDEPENDENT RV32I SCOREBOARD PASSED"
        );

        // Do not call $finish here.
        // Allow the original regression testbench
        // to generate its complete final report.

    endtask

    // ==========================================
    // CHECK SIMULATION COMPLETION
    // ==========================================

    final begin

        if (!scoreboard_done)

            $error(
                "Independent scoreboard did not complete"
            );

        else if (
            total_packets != EXPECTED_PACKETS ||
            total_matched != EXPECTED_PACKETS ||
            total_mismatched != 0 ||
            total_fields != EXPECTED_FIELDS ||
            total_field_passed != EXPECTED_FIELDS ||
            total_field_failed != 0
        )

            $error(
                "Independent scoreboard final validation failed"
            );

        else

            $display(
                "Independent scoreboard completion verified"
            );

    end

endmodule

