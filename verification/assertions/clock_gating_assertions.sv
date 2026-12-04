
`timescale 1ns/1ps

module clock_gating_assertions (

    input logic clk,
    input logic en,
    input logic test_en,
    input logic gclk

);

    // Independent protocol reference.
    // Does not access the DUT's internal latch.

    logic expected_enable = 1'bx;

    bit armed = 0;

    realtime root_rise_time;
    realtime root_fall_time;
    realtime gated_rise_time;

    bit root_rise_seen = 0;
    bit root_fall_seen = 0;
    bit gated_pulse_open = 0;

    longint unsigned root_edges = 0;
    longint unsigned gated_edges = 0;
    longint unsigned expected_edges = 0;

    longint unsigned protocol_checks = 0;
    longint unsigned protocol_failures = 0;

    // ==========================================
    // CHECK HELPER
    // ==========================================

    task automatic check_protocol(
        input logic condition,
        input string message
    );

        protocol_checks++;

        if (condition !== 1'b1) begin

            protocol_failures++;

            $fatal(
                1,
                "[CLOCK PROTOCOL] %m time=%0t %s",
                $time,
                message
            );

        end

    endtask

    // ==========================================
    // INDEPENDENT ENABLE TRACKING
    // ==========================================

    always @(clk or en or test_en) begin

        if (clk === 1'b0) begin

            expected_enable = en | test_en;

            if (!$isunknown(expected_enable))
                armed = 1;

        end

    end

    // ==========================================
    // ROOT CLOCK RISING EDGE
    // ==========================================

    always @(posedge clk) begin

        root_rise_time = $realtime;
        root_rise_seen = 1;

        if (armed) begin

            root_edges++;

            check_protocol(
                !$isunknown(expected_enable),
                "Unknown expected enable"
            );

            if (expected_enable)
                expected_edges++;

            // Allow zero-delay RTL to settle.

            #1ps;

            check_protocol(
                gclk === expected_enable,
                "Missing or unexpected gated pulse"
            );

        end

    end

    // ==========================================
    // ROOT CLOCK FALLING EDGE
    // ==========================================

    always @(negedge clk) begin

        root_fall_time = $realtime;
        root_fall_seen = 1;

        if (armed) begin

            #1ps;

            check_protocol(
                gclk === 1'b0,
                "Gated clock high during low phase"
            );

        end

    end

    // ==========================================
    // GATED CLOCK RISING EDGE
    // ==========================================

    always @(posedge gclk) begin

        if (armed) begin

            gated_edges++;

            gated_rise_time = $realtime;

            check_protocol(
                !gated_pulse_open,
                "Overlapping gated pulses"
            );

            gated_pulse_open = 1;

            #1ps;

            check_protocol(
                clk === 1'b1,
                "Gated rising edge while root low"
            );

            check_protocol(
                root_rise_seen &&
                gated_rise_time == root_rise_time,
                "Gated rising edge not root-aligned"
            );

            check_protocol(
                expected_enable === 1'b1,
                "Clock pulse without enable"
            );

        end

    end

    // ==========================================
    // GATED CLOCK FALLING EDGE
    // ==========================================

    always @(negedge gclk) begin

        if (armed && gated_pulse_open) begin

            automatic realtime fall_time;

            fall_time = $realtime;

            gated_pulse_open = 0;

            #1ps;

            check_protocol(
                clk === 1'b0,
                "Truncated gated-clock pulse"
            );

            check_protocol(
                root_fall_seen &&
                fall_time == root_fall_time,
                "Gated falling edge not root-aligned"
            );

            check_protocol(
                (fall_time - gated_rise_time) ==
                (root_fall_time - root_rise_time),
                "Incorrect gated pulse width"
            );

        end

    end

    // ==========================================
    // SYSTEMVERILOG ASSERTIONS
    // ==========================================

    property p_low_phase;

        @(negedge clk)
        armed |-> ##0
        (gclk inside {1'b0, 1'b1});

    endproperty

    a_low_phase_known:
        assert property (p_low_phase)
        else $fatal(1, "%m Unknown gated clock");

    property p_enable_known;

        @(posedge clk)
        armed |-> !$isunknown(expected_enable);

    endproperty

    a_enable_known:
        assert property (p_enable_known)
        else $fatal(1, "%m Unknown gate enable");

    // ==========================================
    // FUNCTIONAL COVERAGE PROPERTIES
    // ==========================================

    c_clock_enabled:
        cover property (
            @(posedge clk)
            armed && expected_enable
        );

    c_clock_disabled:
        cover property (
            @(posedge clk)
            armed && !expected_enable
        );

    c_clock_wakeup:
        cover property (
            @(posedge clk)
            (armed && !expected_enable)
            ##1
            (armed && expected_enable)
        );

    c_clock_sleep:
        cover property (
            @(posedge clk)
            (armed && expected_enable)
            ##1
            (armed && !expected_enable)
        );

    c_test_bypass:
        cover property (
            @(posedge clk)
            armed && test_en && !en
        );

    // ==========================================
    // FINAL INDEPENDENT EDGE ACCOUNTING
    // ==========================================

    final begin

        if (armed) begin

            assert (gated_edges == expected_edges)

            else $error(
                "%m Edge count mismatch expected=%0d actual=%0d",
                expected_edges,
                gated_edges
            );

            $display(
                "CLOCK_CHECKER %m root=%0d expected=%0d actual=%0d checks=%0d failures=%0d",
                root_edges,
                expected_edges,
                gated_edges,
                protocol_checks,
                protocol_failures
            );

        end

    end

endmodule

