
`timescale 1ns/1ps

module icg_cell_tb;

    logic clk     = 1'b0;
    logic en      = 1'b0;
    logic test_en = 1'b0;

    logic gclk;

    int pass_count = 0;
    int fail_count = 0;

    int source_edges = 0;
    int gated_edges  = 0;

    int pulse_errors = 0;
    int edge_errors  = 0;

    int base_source;
    int base_gated;

    int measured_source;
    int measured_gated;

    realtime last_source_rise;
    realtime gated_rise_time;

    bit pulse_active = 0;

    real gating_efficiency;

    // 100 MHz system clock
    always #5 clk = ~clk;

    icg_cell dut (
        .clk(clk),
        .en(en),
        .test_en(test_en),
        .gclk(gclk)
    );

    // =====================================
    // SELF-CHECKING TASK
    // =====================================

    task automatic check_clock (

        input logic expected,
        input string test_name

    );

        if (gclk === expected) begin

            pass_count++;

            $display(
                "PASS: %s | gclk=%b",
                test_name, gclk
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s | Expected=%b Actual=%b",
                test_name, expected, gclk
            );

        end

    endtask

    task automatic check_condition (

        input logic condition,
        input string test_name

    );

        if (condition === 1'b1) begin

            pass_count++;
            $display("PASS: %s", test_name);

        end
        else begin

            fail_count++;
            $error("FAIL: %s", test_name);

        end

    endtask

    // =====================================
    // SOURCE CLOCK MONITOR
    // =====================================

    always @(posedge clk) begin

        source_edges++;
        last_source_rise = $realtime;

    end

    // =====================================
    // GATED CLOCK RISING EDGE MONITOR
    // =====================================

    always @(posedge gclk) begin

        gated_edges++;

        gated_rise_time = $realtime;
        pulse_active = 1;

        // Allow source-clock monitor to settle.
        #0.001;

        if (clk !== 1'b1 ||
            gated_rise_time != last_source_rise) begin

            edge_errors++;

            $error(
                "Unexpected gated clock rising edge"
            );

        end

    end

    // =====================================
    // GATED CLOCK PULSE WIDTH MONITOR
    // =====================================

    always @(negedge gclk) begin

        if (pulse_active) begin

            if (($realtime - gated_rise_time)
                != 5.0) begin

                pulse_errors++;

                $error(
                    "Invalid clock pulse width: %0.3f ns",
                    $realtime - gated_rise_time
                );

            end

            pulse_active = 0;

        end

    end

    // =====================================
    // DIRECTED VERIFICATION
    // =====================================

    initial begin

        $display("================================");
        $display(" ICG CELL VERIFICATION");
        $display("================================");

        // T01: Disabled clock

        @(negedge clk);
        #1;
        en = 0;
        test_en = 0;

        @(posedge clk);
        #1;
        check_clock(0, "T01_DISABLED_CLOCK");

        // T02: Normal clock propagation

        @(negedge clk);
        #1;
        en = 1;

        @(posedge clk);
        #1;
        check_clock(1, "T02_ENABLED_CLOCK");

        @(negedge clk);
        #1;
        check_clock(0, "T02_CLOCK_FALL");

        // T03: Enable asserted during HIGH

        en = 0;

        @(posedge clk);
        #1;
        check_clock(0, "T03_INITIAL_DISABLED");

        en = 1;

        #1;
        check_clock(0, "T03_NO_MID_CYCLE_RISE");

        @(posedge clk);
        #1;
        check_clock(1, "T03_NEXT_PULSE_ENABLED");

        // T04: Enable deasserted during HIGH

        en = 0;

        #1;
        check_clock(1, "T04_NO_TRUNCATED_PULSE");

        @(negedge clk);
        #1;
        check_clock(0, "T04_NORMAL_FALL");

        @(posedge clk);
        #1;
        check_clock(0, "T04_NEXT_PULSE_DISABLED");

        // T05: Test-mode override

        @(negedge clk);
        #1;
        en = 0;
        test_en = 1;

        @(posedge clk);
        #1;
        check_clock(1, "T05_TEST_OVERRIDE");

        // T06: Test enable asserted during HIGH

        @(negedge clk);
        #1;
        test_en = 0;

        @(posedge clk);
        #1;
        check_clock(0, "T06_INITIAL_DISABLED");

        test_en = 1;

        #1;
        check_clock(0, "T06_NO_TEST_GLITCH");

        @(posedge clk);
        #1;
        check_clock(1, "T06_NEXT_TEST_PULSE");

        // T07: Test enable deasserted during HIGH

        test_en = 0;

        #1;
        check_clock(1, "T07_TEST_PULSE_RETAINED");

        @(posedge clk);
        #1;
        check_clock(0, "T07_TEST_CLOCK_DISABLED");

        // T08: Combined enable interaction

        @(negedge clk);
        #1;
        en = 1;
        test_en = 1;

        @(posedge clk);
        #1;
        check_clock(1, "T08_BOTH_ENABLES");

        @(negedge clk);
        #1;
        test_en = 0;

        @(posedge clk);
        #1;
        check_clock(1, "T08_FUNCTIONAL_OVERRIDE");

        @(negedge clk);
        #1;
        en = 0;
        test_en = 1;

        @(posedge clk);
        #1;
        check_clock(1, "T08_TEST_OVERRIDE");

        // T09: Rapid enable changes during HIGH

        @(negedge clk);
        #1;
        en = 0;
        test_en = 0;

        @(posedge clk);
        #0.5;

        en = 1;
        #0.5;
        check_clock(0, "T09_HIGH_PHASE_TOGGLE_1");

        en = 0;
        #0.5;
        check_clock(0, "T09_HIGH_PHASE_TOGGLE_2");

        en = 1;
        #0.5;
        check_clock(0, "T09_HIGH_PHASE_TOGGLE_3");

        @(posedge clk);
        #1;
        check_clock(1, "T09_NEXT_VALID_PULSE");

        // =====================================
        // CLOCK GATING EFFICIENCY EXPERIMENT
        // =====================================

        @(negedge clk);
        #1;

        en = 0;
        test_en = 0;

        base_source = source_edges;
        base_gated  = gated_edges;

        // 20 source clock cycles.
        // Enable exactly 5 gated clock pulses.

        for (int i = 0; i < 20; i++) begin

            en = (i < 5);

            @(posedge clk);
            #1;

            check_clock(
                (i < 5),
                $sformatf("EFFICIENCY_CYCLE_%0d", i)
            );

            @(negedge clk);
            #1;

        end

        measured_source =
            source_edges - base_source;

        measured_gated =
            gated_edges - base_gated;

        gating_efficiency =

            100.0 *
            (1.0 -
            real'(measured_gated) /
            real'(measured_source));

        check_condition(
            measured_source == 20,
            "SOURCE_EDGE_COUNT"
        );

        check_condition(
            measured_gated == 5,
            "GATED_EDGE_COUNT"
        );

        check_condition(
            gating_efficiency == 75.0,
            "GATING_EFFICIENCY"
        );

        check_condition(
            pulse_errors == 0,
            "T10_NO_INVALID_PULSE_WIDTH"
        );

        check_condition(
            edge_errors == 0,
            "T11_NO_UNEXPECTED_EDGES"
        );

        // =====================================
        // VERIFICATION SUMMARY
        // =====================================

        $display("================================");
        $display(" ICG VERIFICATION SUMMARY");
        $display("================================");

        $display(
            "Total Tests      : %0d",
            pass_count + fail_count
        );

        $display("Passed           : %0d", pass_count);
        $display("Failed           : %0d", fail_count);

        $display(
            "Source Pulses    : %0d",
            measured_source
        );

        $display(
            "Gated Pulses     : %0d",
            measured_gated
        );

        $display(
            "Suppressed Pulses: %0d",
            measured_source - measured_gated
        );

        $display(
            "Gating Efficiency: %0.2f%%",
            gating_efficiency
        );

        $display("Pulse Errors     : %0d", pulse_errors);
        $display("Edge Errors      : %0d", edge_errors);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "ICG VERIFICATION FAILED");

        $display("ICG VERIFICATION PASSED");

        $finish;

    end

    // Simulation timeout
    initial begin

        #10000;

        $fatal(1, "ICG TEST TIMEOUT");

    end

endmodule

