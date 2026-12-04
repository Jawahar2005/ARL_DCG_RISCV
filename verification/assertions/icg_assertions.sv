
`timescale 1ns/1ps

module icg_assertions (

    input logic clk,
    input logic en,
    input logic test_en,

    input logic en_latched,
    input logic gclk

);

    // Check settled signals after RTL updates.
    // Deferred immediate assertions avoid
    // delta-cycle races in combinational logic.

    always @(clk or gclk) begin

        a_low_clock:

            assert final (
                (clk !== 1'b0) ||
                (gclk === 1'b0)
            )
            else $error(
                "ICG output HIGH while source LOW"
            );

    end

    always @(clk or en or test_en or en_latched) begin

        a_latch_transparent:

            assert final (
                (clk !== 1'b0) ||
                (en_latched === (en | test_en))
            )
            else $error(
                "ICG latch transparency failure"
            );

    end

    always @(clk or en_latched or gclk) begin

        a_output_equation:

            assert final (
                gclk === (clk & en_latched)
            )
            else $error(
                "ICG output equation failure"
            );

    end

    // At the source rising edge, the enable
    // captured during the low phase must be known.

    a_known_enable:

        assert property (

            @(posedge clk)

            !$isunknown(en_latched)

        )
        else $error(
            "Unknown clock enable at rising edge"
        );

    // Functional coverage properties

    c_functional_enable:

        cover property (
            @(posedge clk)
            en && !test_en && en_latched
        );

    c_clock_disabled:

        cover property (
            @(posedge clk)
            !en && !test_en && !en_latched
        );

    c_test_override:

        cover property (
            @(posedge clk)
            !en && test_en && en_latched
        );

    c_enable_transition:

        cover property (
            @(posedge clk)
            !en_latched ##1 en_latched
        );

    c_disable_transition:

        cover property (
            @(posedge clk)
            en_latched ##1 !en_latched
        );

endmodule

bind icg_cell icg_assertions u_icg_assertions (.*);

