
module clock_gating_unit #(

    parameter bit ENABLE_GATING   = 1'b1,
    parameter bit ENABLE_COUNTERS = 1'b1

)(

    input logic clk,
    input logic rst_n,

    // Functional enables from APMU
    input logic rs1_en,
    input logic rs2_en,
    input logic imm_en,
    input logic rd_en,

    // Test-mode override
    input logic test_en,

    // Physical gated clocks
    output wire rs1_clk,
    output wire rs2_clk,
    output wire imm_clk,
    output wire rd_clk,

    // Actual clock-edge counters
    output logic [63:0] source_edges,

    output logic [63:0] rs1_edges,
    output logic [63:0] rs2_edges,
    output logic [63:0] imm_edges,
    output logic [63:0] rd_edges,

    // Aggregate research metrics
    output wire [63:0] possible_bank_edges,
    output wire [63:0] actual_bank_edges,
    output wire [63:0] suppressed_bank_edges,

    output wire [63:0] possible_bit_edges,
    output wire [63:0] actual_bit_edges,
    output wire [63:0] suppressed_bit_edges

);

    // =====================================
    // 1. PHYSICAL CLOCK GENERATION
    // =====================================

    generate

        if (ENABLE_GATING) begin : g_clock_gating

            icg_cell u_icg_rs1 (

                .clk(clk),
                .en(rs1_en),
                .test_en(test_en),
                .gclk(rs1_clk)

            );

            icg_cell u_icg_rs2 (

                .clk(clk),
                .en(rs2_en),
                .test_en(test_en),
                .gclk(rs2_clk)

            );

            icg_cell u_icg_imm (

                .clk(clk),
                .en(imm_en),
                .test_en(test_en),
                .gclk(imm_clk)

            );

            icg_cell u_icg_rd (

                .clk(clk),
                .en(rd_en),
                .test_en(test_en),
                .gclk(rd_clk)

            );

        end
        else begin : g_ungated

            // Static ungated configuration

            assign rs1_clk = clk;
            assign rs2_clk = clk;
            assign imm_clk = clk;
            assign rd_clk  = clk;

        end

    endgenerate

    // =====================================
    // 2. ACTUAL CLOCK-EDGE MONITORING
    // =====================================

    generate

        if (ENABLE_COUNTERS) begin : g_counters

            // Original clock counter

            always_ff @(posedge clk or negedge rst_n) begin

                if (!rst_n)
                    source_edges <= 64'd0;
                else
                    source_edges <= source_edges + 64'd1;

            end

            // RS1 gated-clock counter

            always_ff @(posedge rs1_clk or negedge rst_n) begin

                if (!rst_n)
                    rs1_edges <= 64'd0;
                else
                    rs1_edges <= rs1_edges + 64'd1;

            end

            // RS2 gated-clock counter

            always_ff @(posedge rs2_clk or negedge rst_n) begin

                if (!rst_n)
                    rs2_edges <= 64'd0;
                else
                    rs2_edges <= rs2_edges + 64'd1;

            end

            // Immediate gated-clock counter

            always_ff @(posedge imm_clk or negedge rst_n) begin

                if (!rst_n)
                    imm_edges <= 64'd0;
                else
                    imm_edges <= imm_edges + 64'd1;

            end

            // Destination gated-clock counter

            always_ff @(posedge rd_clk or negedge rst_n) begin

                if (!rst_n)
                    rd_edges <= 64'd0;
                else
                    rd_edges <= rd_edges + 64'd1;

            end

        end
        else begin : g_no_counters

            assign source_edges = 64'd0;

            assign rs1_edges = 64'd0;
            assign rs2_edges = 64'd0;
            assign imm_edges = 64'd0;
            assign rd_edges  = 64'd0;

        end

    endgenerate

    // =====================================
    // 3. BANK-CLOCK ACTIVITY METRICS
    // =====================================

    assign possible_bank_edges =

        source_edges * 64'd4;

    assign actual_bank_edges =

        rs1_edges +
        rs2_edges +
        imm_edges +
        rd_edges;

    assign suppressed_bank_edges =

        possible_bank_edges -
        actual_bank_edges;

    // =====================================
    // 4. WEIGHTED BIT-CLOCK METRICS
    // =====================================

    assign possible_bit_edges =

        source_edges * 64'd101;

    assign actual_bit_edges =

        (rs1_edges * 64'd32) +
        (rs2_edges * 64'd32) +
        (imm_edges * 64'd32) +
        (rd_edges  * 64'd5);

    assign suppressed_bit_edges =

        possible_bit_edges -
        actual_bit_edges;

endmodule

