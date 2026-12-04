
`timescale 1ns/1ps

module clock_gating_unit_tb;

    logic clk = 0;
    logic rst_n = 1;

    logic rs1_en = 0;
    logic rs2_en = 0;
    logic imm_en = 0;
    logic rd_en  = 0;

    logic test_en = 0;

    wire rs1_clk;
    wire rs2_clk;
    wire imm_clk;
    wire rd_clk;

    logic [63:0] source_edges;

    logic [63:0] rs1_edges;
    logic [63:0] rs2_edges;
    logic [63:0] imm_edges;
    logic [63:0] rd_edges;

    wire [63:0] possible_bank_edges;
    wire [63:0] actual_bank_edges;
    wire [63:0] suppressed_bank_edges;

    wire [63:0] possible_bit_edges;
    wire [63:0] actual_bit_edges;
    wire [63:0] suppressed_bit_edges;

    wire [3:0] gated_clocks;

    assign gated_clocks = {

        rs1_clk,
        rs2_clk,
        imm_clk,
        rd_clk

    };

    wire [3:0] bypass_clocks;

    wire [63:0] disabled_source_edges;
    wire [63:0] disabled_actual_edges;

    int pass_count = 0;
    int fail_count = 0;

    int pulse_errors = 0;
    int edge_errors = 0;

    realtime last_source_rise;

    // =====================================
    // 1. MAIN DUT
    // =====================================

    clock_gating_unit #(

        .ENABLE_GATING(1'b1),
        .ENABLE_COUNTERS(1'b1)

    ) dut (.*);

    // =====================================
    // 2. UNGATED CONFIGURATION
    // =====================================

    clock_gating_unit #(

        .ENABLE_GATING(1'b0),
        .ENABLE_COUNTERS(1'b0)

    ) dut_bypass (

        .clk(clk),
        .rst_n(rst_n),

        .rs1_en(rs1_en),
        .rs2_en(rs2_en),
        .imm_en(imm_en),
        .rd_en(rd_en),

        .test_en(test_en),

        .rs1_clk(bypass_clocks[3]),
        .rs2_clk(bypass_clocks[2]),
        .imm_clk(bypass_clocks[1]),
        .rd_clk(bypass_clocks[0]),

        .source_edges(disabled_source_edges),

        .rs1_edges(),
        .rs2_edges(),
        .imm_edges(),
        .rd_edges(),

        .possible_bank_edges(),
        .actual_bank_edges(disabled_actual_edges),
        .suppressed_bank_edges(),

        .possible_bit_edges(),
        .actual_bit_edges(),
        .suppressed_bit_edges()

    );

    // 100 MHz source clock

    always #5 clk = ~clk;

    // =====================================
    // 3. CHECK TASK
    // =====================================

    task automatic check(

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
    // 4. APPLY FUNCTIONAL ENABLES
    // =====================================

    task automatic set_enables(

        input logic [3:0] mask

    );

        {rs1_en,rs2_en,imm_en,rd_en} = mask;

    endtask

    // =====================================
    // 5. CHECK ONE COMPLETE CLOCK CYCLE
    // =====================================

    task automatic check_cycle(

        input logic [3:0] mask,
        input logic test_mode,
        input string name

    );

        logic [3:0] expected;

        @(negedge clk);

        #1;

        set_enables(mask);

        test_en = test_mode;

        expected = test_mode ? 4'b1111 : mask;

        @(posedge clk);

        #1;

        check(

            gated_clocks === expected,

            {name, "_HIGH_PHASE"}

        );

        check(

            bypass_clocks === 4'b1111,

            {name, "_BYPASS_HIGH"}

        );

        @(negedge clk);

        #1;

        check(

            gated_clocks === 4'b0000,

            {name, "_LOW_PHASE"}

        );

        check(

            bypass_clocks === 4'b0000,

            {name, "_BYPASS_LOW"}

        );

    endtask

    // =====================================
    // 6. SOURCE CLOCK TIMESTAMP
    // =====================================

    always @(posedge clk)

        last_source_rise = $realtime;

    // =====================================
    // 7. INDEPENDENT CLOCK MONITORS
    // =====================================

    generate

        for (genvar i = 0; i < 4; i++) begin : g_monitor

            realtime rise_time;

            bit pulse_active = 0;

            always @(posedge gated_clocks[i]) begin

                if (rst_n) begin

                    rise_time = $realtime;

                    pulse_active = 1;

                    // Allow source-edge monitor to settle

                    #0.001;

                    if ((clk !== 1'b1) ||

                        (rise_time != last_source_rise)) begin

                        edge_errors++;

                        $error(

                            "Unexpected rising edge: bank %0d",

                            i

                        );

                    end

                end

            end

            always @(negedge gated_clocks[i]) begin

                if (pulse_active) begin

                    if (($realtime - rise_time) != 5.0) begin

                        pulse_errors++;

                        $error(

                            "Incorrect pulse width: bank %0d",

                            i

                        );

                    end

                    pulse_active = 0;

                end

            end

        end

    endgenerate

    // =====================================
    // 8. MAIN VERIFICATION
    // =====================================

    initial begin

        $display("==============================");
        $display(" CLOCK GATING UNIT TEST");
        $display("==============================");

        // Explicit asynchronous reset transition

        #1;
        rst_n = 0;

        repeat (2) @(negedge clk);

        #1;

        check(

            source_edges == 0 &&
            actual_bank_edges == 0,

            "RESET_COUNTERS"

        );

        rst_n = 1;

        // All functional enable combinations

        for (int i = 0; i < 16; i++) begin

            check_cycle(

                i[3:0],
                1'b0,

                $sformatf("FUNCTIONAL_%04b", i[3:0])

            );

        end

        // Test override for all combinations

        for (int i = 0; i < 16; i++) begin

            check_cycle(

                i[3:0],
                1'b1,

                $sformatf("TEST_OVERRIDE_%04b", i[3:0])

            );

        end

        // =================================
        // 9. HIGH-PHASE ENABLE ASSERTION
        // =================================

        @(negedge clk);
        #1;

        test_en = 0;
        set_enables(4'b0000);

        @(posedge clk);
        #1;

        check(

            gated_clocks == 0,

            "HIGH_ASSERT_INITIAL_OFF"

        );

        set_enables(4'b1111);

        #1;

        check(

            gated_clocks == 0,

            "HIGH_ASSERT_NO_GLITCH"

        );

        @(negedge clk);
        @(posedge clk);

        #1;

        check(

            gated_clocks == 4'b1111,

            "HIGH_ASSERT_NEXT_PULSE"

        );

        // =================================
        // 10. HIGH-PHASE ENABLE DEASSERTION
        // =================================

        set_enables(4'b0000);

        #1;

        check(

            gated_clocks == 4'b1111,

            "HIGH_DEASSERT_NO_TRUNCATION"

        );

        @(negedge clk);
        #1;

        check(

            gated_clocks == 0,

            "HIGH_DEASSERT_NORMAL_FALL"

        );

        @(posedge clk);
        #1;

        check(

            gated_clocks == 0,

            "HIGH_DEASSERT_NEXT_OFF"

        );

        // =================================
        // 11. HIGH-PHASE TEST OVERRIDE
        // =================================

        test_en = 1;

        #1;

        check(

            gated_clocks == 0,

            "TEST_ASSERT_NO_GLITCH"

        );

        @(negedge clk);
        @(posedge clk);

        #1;

        check(

            gated_clocks == 4'b1111,

            "TEST_ASSERT_NEXT_PULSE"

        );

        test_en = 0;

        #1;

        check(

            gated_clocks == 4'b1111,

            "TEST_DEASSERT_NO_TRUNCATION"

        );

        @(negedge clk);
        @(posedge clk);

        #1;

        check(

            gated_clocks == 0,

            "TEST_DEASSERT_NEXT_OFF"

        );

        // =================================
        // 12. CONTROLLED COUNTER TEST
        // =================================

        @(negedge clk);
        #1;

        rst_n = 0;

        set_enables(4'b0000);
        test_en = 0;

        @(negedge clk);
        #1;

        rst_n = 1;

        // Exactly 20 source-clock cycles:
        //
        // RS1 enabled for 10 cycles
        // RS2 enabled for  5 cycles
        // IMM enabled for  8 cycles
        // RD  enabled for  2 cycles

        for (int i = 0; i < 20; i++) begin

            set_enables({

                (i < 10),
                (i < 5),
                (i < 8),
                (i < 2)

            });

            @(posedge clk);
            #1;

            @(negedge clk);
            #1;

        end

        set_enables(4'b0000);

        // =================================
        // 13. COUNTER VERIFICATION
        // =================================

        check(source_edges == 20,
              "SOURCE_EDGES");

        check(rs1_edges == 10,
              "RS1_EDGES");

        check(rs2_edges == 5,
              "RS2_EDGES");

        check(imm_edges == 8,
              "IMM_EDGES");

        check(rd_edges == 2,
              "RD_EDGES");

        check(possible_bank_edges == 80,
              "POSSIBLE_BANK_EDGES");

        check(actual_bank_edges == 25,
              "ACTUAL_BANK_EDGES");

        check(suppressed_bank_edges == 55,
              "SUPPRESSED_BANK_EDGES");

        check(possible_bit_edges == 2020,
              "POSSIBLE_BIT_EDGES");

        check(actual_bit_edges == 746,
              "ACTUAL_BIT_EDGES");

        check(suppressed_bit_edges == 1274,
              "SUPPRESSED_BIT_EDGES");

        check(disabled_source_edges == 0 &&
              disabled_actual_edges == 0,
              "COUNTERS_DISABLED");

        check(pulse_errors == 0,
              "NO_PULSE_WIDTH_ERRORS");

        check(edge_errors == 0,
              "NO_EDGE_ALIGNMENT_ERRORS");

        // =================================
        // 14. FINAL SUMMARY
        // =================================

        $display("==============================");
        $display(" CLOCK GATING UNIT SUMMARY");
        $display("==============================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("Source Edges     : %0d", source_edges);
        $display("RS1 Edges        : %0d", rs1_edges);
        $display("RS2 Edges        : %0d", rs2_edges);
        $display("IMM Edges        : %0d", imm_edges);
        $display("RD Edges         : %0d", rd_edges);

        $display("Possible Edges   : %0d",
                 possible_bank_edges);

        $display("Actual Edges     : %0d",
                 actual_bank_edges);

        $display("Suppressed Edges : %0d",
                 suppressed_bank_edges);

        $display("Bank Efficiency  : %0.2f%%",

            100.0 * suppressed_bank_edges /
            possible_bank_edges

        );

        $display("Bit Efficiency   : %0.2f%%",

            100.0 * suppressed_bit_edges /
            possible_bit_edges

        );

        $display("Pulse Errors     : %0d", pulse_errors);
        $display("Edge Errors      : %0d", edge_errors);

        if (fail_count != 0)

            $fatal(1, "CLOCK GATING UNIT FAILED");

        $display("CLOCK GATING UNIT PASSED");

        $finish;

    end

    initial begin

        #10000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

