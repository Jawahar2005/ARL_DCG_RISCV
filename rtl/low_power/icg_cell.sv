
module icg_cell (

    input  logic clk,
    input  logic en,
    input  logic test_en,

    output logic gclk

);

    // Internal latched clock enable
    logic en_latched;

    // Low-level-sensitive latch
    // Enable can change only while clk is LOW.
    always_latch begin

        if (!clk)
            en_latched <= en | test_en;

    end

    // Gated clock generation
    assign gclk = clk & en_latched;

endmodule

