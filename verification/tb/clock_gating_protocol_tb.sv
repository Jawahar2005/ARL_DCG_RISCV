
`timescale 1ns/1ps

module clock_gating_protocol_tb;

    logic clk = 0;
    logic en = 0;
    logic test_en = 0;
    logic rst_n = 0;

    wire gclk;

    logic [31:0] payload_in = 0;
    logic [31:0] payload_out;

    int passed = 0;
    int failed = 0;

    int root_count = 0;
    int gated_count = 0;

    int saved_count;

    logic [31:0] saved_payload;

    // Device under test

    icg_cell dut (
        .clk     (clk),
        .en      (en),
        .test_en (test_en),
        .gclk    (gclk)
    );

    // 100 MHz root clock

    always #5 clk = ~clk;

    // Representative gated register bank

    always_ff @(posedge gclk or negedge rst_n) begin

        if (!rst_n)

            payload_out <= 0;

        else

            payload_out <= payload_in;

    end

    // ==========================================
    // INDEPENDENT EDGE COUNTERS
    // ==========================================

    always @(posedge clk)
        root_count++;

    always @(posedge gclk)
        gated_count++;

    // ==========================================
    // CHECK TASK
    // ==========================================

    task automatic check(
        input logic condition,
        input string message
    );

        if (condition === 1'b1) begin

            passed++;

            $display("PASS: %s", message);

        end

        else begin

            failed++;

            $error("FAIL: %s", message);

        end

    endtask

    // ==========================================
    // WAIT FOR SAFE LOW PHASE
    // ==========================================

    task automatic low_phase();

        @(negedge clk);

        #1ns;

    endtask

    // ==========================================
    // WAIT FOR SETTLED HIGH PHASE
    // ==========================================

    task automatic high_phase();

        @(posedge clk);

        #1ns;

    endtask

    // ==========================================
    // MAIN TEST SEQUENCE
    // ==========================================

    initial begin

        $display("====================================");
        $display(" CLOCK GATING PROTOCOL VERIFICATION");
        $display("====================================");

        // Ensure asynchronous reset transition.

        #1ns;

        rst_n = 1;

        #1ns;

        rst_n = 0;

        #1ns;

        check(
            payload_out === 32'b0,
            "Asynchronous reset"
        );

        check(
            gclk === 1'b0,
            "Initial gated clock low"
        );

        low_phase();

        rst_n = 1;

        // ======================================
        // TEST 1: CLOCK DISABLED
        // ======================================

        $display("TEST 1: Clock disabled");

        en = 0;

        test_en = 0;

        saved_count = gated_count;

        repeat (4) begin

            high_phase();

            check(
                gclk === 1'b0,
                "Disabled clock remains low"
            );

        end

        check(
            gated_count == saved_count,
            "No disabled clock edges"
        );

        // ======================================
        // TEST 2: NORMAL CLOCK ENABLE
        // ======================================

        $display("TEST 2: Normal clock enable");

        low_phase();

        en = 1;

        payload_in = 32'h12345678;

        saved_count = gated_count;

        repeat (4) begin

            high_phase();

            check(
                gclk === 1'b1,
                "Enabled clock propagates"
            );

        end

        check(
            gated_count == saved_count + 4,
            "Exactly four enabled edges"
        );

        check(
            payload_out === 32'h12345678,
            "Enabled register captures data"
        );

        // ======================================
        // TEST 3: DISABLE DURING HIGH PHASE
        // ======================================

        $display("TEST 3: High-phase disable");

        en = 0;

        #1ns;

        check(
            gclk === 1'b1,
            "High-phase disable does not truncate"
        );

        low_phase();

        check(
            gclk === 1'b0,
            "Pulse ends at root falling edge"
        );

        high_phase();

        check(
            gclk === 1'b0,
            "Next clock pulse suppressed"
        );

        // ======================================
        // TEST 4: ENABLE DURING HIGH PHASE
        // ======================================

        $display("TEST 4: High-phase enable");

        saved_count = gated_count;

        en = 1;

        #1ns;

        check(
            gclk === 1'b0,
            "High-phase enable creates no pulse"
        );

        check(
            gated_count == saved_count,
            "No unexpected rising edge"
        );

        high_phase();

        check(
            gclk === 1'b1,
            "Clock wakes on next root edge"
        );

        check(
            gated_count == saved_count + 1,
            "Exactly one wakeup edge"
        );

        // ======================================
        // TEST 5: BANK RETENTION
        // ======================================

        $display("TEST 5: Bank retention");

        low_phase();

        en = 0;

        saved_payload = payload_out;

        saved_count = gated_count;

        for (int i = 0; i < 8; i++) begin

            payload_in = 32'hA5000000 + i;

            high_phase();

            check(
                payload_out === saved_payload,
                "Disabled bank retains payload"
            );

            low_phase();

        end

        check(
            gated_count == saved_count,
            "Retention interval has no clock edges"
        );

        // ======================================
        // TEST 6: BANK WAKEUP
        // ======================================

        $display("TEST 6: Bank wakeup");

        payload_in = 32'hCAFEBABE;

        en = 1;

        high_phase();

        check(
            gclk === 1'b1,
            "Wakeup clock propagated"
        );

        check(
            payload_out === 32'hCAFEBABE,
            "Wakeup captures latest payload"
        );

        // ======================================
        // TEST 7: TEST-ENABLE BYPASS
        // ======================================

        $display("TEST 7: Test-enable bypass");

        low_phase();

        en = 0;

        test_en = 1;

        saved_count = gated_count;

        repeat (4) begin

            high_phase();

            check(
                gclk === 1'b1,
                "Test enable forces clock"
            );

        end

        check(
            gated_count == saved_count + 4,
            "Four test-enable edges"
        );

        // ======================================
        // TEST 8: HIGH-PHASE TEST DISABLE
        // ======================================

        $display("TEST 8: High-phase test disable");

        test_en = 0;

        #1ns;

        check(
            gclk === 1'b1,
            "Test disable preserves active pulse"
        );

        high_phase();

        check(
            gclk === 1'b0,
            "Test disable suppresses next pulse"
        );

        // ======================================
        // TEST 9: HIGH-PHASE TEST ENABLE
        // ======================================

        $display("TEST 9: High-phase test enable");

        test_en = 1;

        #1ns;

        check(
            gclk === 1'b0,
            "Test enable creates no partial pulse"
        );

        high_phase();

        check(
            gclk === 1'b1,
            "Test enable wakes next cycle"
        );

        // ======================================
        // TEST 10: RAPID HIGH-PHASE TOGGLING
        // ======================================

        $display("TEST 10: Rapid enable toggling");

        low_phase();

        test_en = 0;

        en = 1;

        high_phase();

        saved_count = gated_count;

        repeat (6) begin

            #200ps;

            en = ~en;

            #1ps;

            check(
                gclk === 1'b1,
                "High-phase toggling preserves pulse"
            );

        end

        check(
            gated_count == saved_count,
            "No extra edges during toggling"
        );

        // ======================================
        // TEST 11: RESET WHILE CLOCK GATED
        // ======================================

        $display("TEST 11: Reset while gated");

        low_phase();

        en = 0;

        test_en = 0;

        high_phase();

        check(
            gclk === 1'b0,
            "Clock disabled before reset"
        );

        rst_n = 0;

        #1ns;

        check(
            payload_out === 32'b0,
            "Gated register resets without clock"
        );

        low_phase();

        rst_n = 1;

        payload_in = 32'hDEADBEEF;

        high_phase();

        check(
            payload_out === 32'b0,
            "Register remains reset while gated"
        );

        low_phase();

        en = 1;

        high_phase();

        check(
            payload_out === 32'hDEADBEEF,
            "Register restarts after reset"
        );

        // ======================================
        // TEST 12: ALL ENABLE COMBINATIONS
        // ======================================

        $display("TEST 12: Enable combinations");

        for (int i = 0; i < 4; i++) begin

            low_phase();

            en = i[0];

            test_en = i[1];

            high_phase();

            check(
                gclk === (en | test_en),
                $sformatf(
                    "Enable combination en=%0b test=%0b",
                    en,
                    test_en
                )
            );

        end

        // ======================================
        // TEST 13: RANDOMIZED PROTOCOL STRESS
        // ======================================

        $display("TEST 13: Random protocol stress");

        for (int i = 0; i < 1000; i++) begin

            automatic bit expected_high;

            low_phase();

            en = $urandom_range(0,1);

            test_en = $urandom_range(0,1);

            payload_in = $urandom();

            expected_high = en | test_en;

            saved_count = gated_count;

            high_phase();

            check(
                gclk === expected_high,
                "Random low-phase enable"
            );

            check(
                gated_count ==
                saved_count + int'(expected_high),
                "Random expected edge count"
            );

            // Change controls during high phase.

            en = $urandom_range(0,1);

            test_en = $urandom_range(0,1);

            #1ns;

            check(
                gclk === expected_high,
                "Random high-phase pulse integrity"
            );

        end

        // ======================================
        // FINAL EDGE AND STATE CHECKS
        // ======================================

        low_phase();

        en = 0;

        test_en = 0;

        high_phase();

        check(
            gclk === 1'b0,
            "Final clock disabled"
        );

        check(
            gated_count <= root_count,
            "Gated edge count within root count"
        );

        low_phase();

        // ======================================
        // FINAL REPORT
        // ======================================

        $display("====================================");
        $display(" CLOCK GATING PROTOCOL SUMMARY");
        $display("====================================");

        $display(
            "Root clock edges  : %0d",
            root_count
        );

        $display(
            "Gated clock edges : %0d",
            gated_count
        );

        $display(
            "Total checks      : %0d",
            passed + failed
        );

        $display(
            "Passed            : %0d",
            passed
        );

        $display(
            "Failed            : %0d",
            failed
        );

        if (failed == 0) begin

            $display(
                "CLOCK GATING PROTOCOL TEST PASSED"
            );

            $finish;

        end

        else begin

            $fatal(
                1,
                "CLOCK GATING PROTOCOL TEST FAILED"
            );

        end

    end

    // ==========================================
    // SIMULATION WATCHDOG
    // ==========================================

    initial begin

        #100000ns;

        $fatal(
            1,
            "Clock gating protocol timeout"
        );

    end

endmodule

