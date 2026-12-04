
`timescale 1ns/1ps

module adaptive_pmu_tb;

    logic clk = 0;
    logic rst_n;

    logic [2:0] power_mode;

    logic id_valid;
    logic id_illegal;
    logic stall;
    logic flush;

    logic [8:0] id_update_mask;
    logic [8:0] data_change_mask;
    logic [8:0] mandatory_mask;

    logic rs1_en, rs2_en, imm_en, rd_en;

    logic [3:0] bank_enable_mask;
    logic [3:0] resource_bank_mask;
    logic [3:0] changed_bank_mask;
    logic [3:0] mandatory_bank_mask;

    logic capture_allowed;
    logic operand_isolation_en;
    logic mode_error;

    logic [63:0] total_cycles;
    logic [63:0] capture_cycles;

    logic [63:0] possible_bank_events;
    logic [63:0] enabled_bank_events;
    logic [63:0] suppressed_bank_events;

    logic [63:0] resource_saved_events;
    logic [63:0] data_saved_events;

    logic [63:0] enabled_bit_events;
    logic [63:0] suppressed_bit_events;

    int pass_count = 0;
    int fail_count = 0;

    adaptive_pmu #(

        .ENABLE_COUNTERS(1'b1)

    ) dut (.*);

    always #5 clk = ~clk;

    // =====================================
    // DEFAULT INPUTS
    // =====================================

    task automatic defaults();

        power_mode = 3'd3;

        id_valid   = 1;
        id_illegal = 0;
        stall      = 0;
        flush      = 0;

        id_update_mask   = 9'b111111111;
        data_change_mask = 9'b111111111;
        mandatory_mask   = 9'b000000000;

    endtask

    // =====================================
    // EXPAND PHYSICAL MASK
    // =====================================

    function automatic logic [8:0] expand_mask(

        input logic [3:0] mask

    );

        expand_mask = {

            mask[3], // RS1
            mask[2], // RS2
            mask[1], // IMM
            1'b0,    // PC
            mask[0], // RD
            3'b000,  // ALU, BR, MEM
            1'b0     // Store data

        };

    endfunction

    // =====================================
    // CHECK TASK
    // =====================================

    task automatic check(

        input logic condition,
        input string test_name,
        input bit verbose = 1

    );

        if (condition === 1'b1) begin

            pass_count++;

            if (verbose)

                $display("PASS: %s", test_name);

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

        end

    endtask

    task automatic check_mask(

        input logic [3:0] expected,
        input string test_name,
        input bit verbose = 1

    );

        #1;

        check(

            (bank_enable_mask === expected) &&

            ({rs1_en,rs2_en,imm_en,rd_en}
             === expected),

            test_name,
            verbose

        );

    endtask

    task automatic tick();

        @(posedge clk);
        #1;

    endtask

    // =====================================
    // MAIN VERIFICATION
    // =====================================

    initial begin

        logic [3:0] expected;

        $display("==============================");
        $display(" ADAPTIVE PMU VERIFICATION");
        $display("==============================");

        defaults();

        rst_n = 0;

        tick();

        // T01: Reset blocks enables

        check_mask(4'b0000, "T01_RESET");

        // T02: Counter reset

        check(

            total_cycles == 0 &&
            possible_bank_events == 0 &&
            enabled_bank_events == 0 &&
            suppressed_bank_events == 0,

            "T02_COUNTER_RESET"

        );

        @(negedge clk);

        rst_n = 1;

        // T03: D0 capture policy

        defaults();
        power_mode = 0;
        id_update_mask = 0;
        data_change_mask = 0;

        check_mask(4'b1111, "T03_D0");

        // T04: D1 capture policy

        power_mode = 1;

        check_mask(4'b1111, "T04_D1");

        // T05: D2 resource gating

        power_mode = 2;
        id_update_mask = expand_mask(4'b1011);

        check_mask(4'b1011, "T05_D2");

        // T06: D3 adaptive gating

        power_mode = 3;
        data_change_mask = expand_mask(4'b0110);

        check_mask(4'b0010, "T06_D3");

        // T07: D4 adaptive gating

        power_mode = 4;

        check_mask(4'b0010, "T07_D4");

        // T08: Operand isolation mode

        check(

            operand_isolation_en == 1,

            "T08_OPERAND_ISOLATION"

        );

        // T09: All data identical

        defaults();
        data_change_mask = 0;

        check_mask(4'b0000, "T09_ALL_EQUAL");

        // T10: All data changed

        defaults();

        check_mask(4'b1111, "T10_ALL_CHANGED");

        // T11: Mandatory update

        defaults();

        id_update_mask = 0;
        data_change_mask = 0;

        mandatory_mask = expand_mask(4'b1001);

        check_mask(4'b1001, "T11_MANDATORY");

        // T12: Stall blocks mandatory updates

        stall = 1;

        check_mask(4'b0000, "T12_STALL");

        // T13: Flush blocks mandatory updates

        stall = 0;
        flush = 1;

        check_mask(4'b0000, "T13_FLUSH");

        // T14: Invalid instruction

        flush = 0;
        id_valid = 0;

        check_mask(4'b0000, "T14_INVALID");

        // T15: Illegal instruction

        id_valid = 1;
        id_illegal = 1;

        check_mask(4'b0000, "T15_ILLEGAL");

        // T16: Store-data resource maps to RS2

        defaults();

        id_update_mask = 9'b000000001;
        data_change_mask = 9'b000000001;

        check_mask(4'b0100, "T16_STORE_DATA");

        // T17: Shared RS2 comparison

        id_update_mask = 9'b000000001;
        data_change_mask = 9'b010000000;

        check_mask(4'b0100, "T17_SHARED_RS2");

        // T18: Nonphysical resource bits

        defaults();

        id_update_mask = 9'b000101110;

        check_mask(4'b0000, "T18_NONPHYSICAL");

        // T19: Reserved mode fallback

        defaults();

        power_mode = 3'd7;
        id_update_mask = 0;
        data_change_mask = 0;

        check_mask(4'b1111, "T19_RESERVED_MODE");

        // T20: Reserved mode diagnostic

        check(

            mode_error &&
            !operand_isolation_en,

            "T20_MODE_ERROR"

        );

        // =====================================
        // EXHAUSTIVE MASK AND MODE TESTING
        // 8 x 16 x 16 x 16 = 32768
        // =====================================

        defaults();

        for (int m = 0; m < 8; m++) begin

            for (int u = 0; u < 16; u++) begin

                for (int d = 0; d < 16; d++) begin

                    for (int o = 0; o < 16; o++) begin

                        power_mode = m[2:0];

                        id_update_mask =
                            expand_mask(u[3:0]);

                        data_change_mask =
                            expand_mask(d[3:0]);

                        mandatory_mask =
                            expand_mask(o[3:0]);

                        case (m)

                            2: expected =
                                u[3:0] | o[3:0];

                            3,4: expected =
                                (u[3:0] & d[3:0]) |
                                o[3:0];

                            default:
                                expected = 4'b1111;

                        endcase

                        #1;

                        check(

                            bank_enable_mask === expected &&

                            {rs1_en,rs2_en,imm_en,rd_en}
                                === expected &&

                            mode_error == (m > 4) &&

                            operand_isolation_en == (m == 4),

                            $sformatf(

                                "MODE_%0d_U_%0d_D_%0d_M_%0d",
                                m,u,d,o

                            ),

                            0

                        );

                    end

                end

            end

            $display(
                "Completed exhaustive mode %0d", m
            );

        end

        // =====================================
        // EXHAUSTIVE PIPELINE SAFETY
        // 8 modes x 16 combinations = 128
        // =====================================

        for (int m = 0; m < 8; m++) begin

            for (int p = 0; p < 16; p++) begin

                defaults();

                power_mode = m[2:0];

                {id_valid,id_illegal,stall,flush}
                    = p[3:0];

                mandatory_mask = 9'b111111111;

                check_mask(

                    (p == 8) ? 4'b1111 : 4'b0000,

                    $sformatf(

                        "SAFETY_MODE_%0d_COMBO_%0d",
                        m,p

                    ),

                    0

                );

            end

        end

        // =====================================
        // CONTROLLED COUNTER VERIFICATION
        // =====================================

        @(negedge clk);

        rst_n = 0;
        defaults();

        tick();

        @(negedge clk);

        rst_n = 1;

        // Cycle 1: D1, all four enabled

        power_mode = 1;

        tick();

        // Cycle 2: D2, RS1 and IMM

        @(negedge clk);

        power_mode = 2;
        id_update_mask = expand_mask(4'b1010);

        tick();

        // Cycle 3: D3, only IMM changed

        @(negedge clk);

        power_mode = 3;

        data_change_mask =
            expand_mask(4'b0010);

        tick();

        // Cycle 4: Pipeline stall

        @(negedge clk);

        stall = 1;

        tick();

        // =====================================
        // COUNTER CHECKS
        // =====================================

        check(total_cycles == 4,
              "C01_TOTAL_CYCLES");

        check(capture_cycles == 3,
              "C02_CAPTURE_CYCLES");

        check(possible_bank_events == 16,
              "C03_POSSIBLE_EVENTS");

        check(enabled_bank_events == 7,
              "C04_ENABLED_EVENTS");

        check(suppressed_bank_events == 9,
              "C05_SUPPRESSED_EVENTS");

        check(resource_saved_events == 4,
              "C06_RESOURCE_SAVED");

        check(data_saved_events == 1,
              "C07_DATA_SAVED");

        check(enabled_bit_events == 197,
              "C08_ENABLED_BITS");

        check(suppressed_bit_events == 207,
              "C09_SUPPRESSED_BITS");

        check(

            possible_bank_events ==

            enabled_bank_events +
            suppressed_bank_events,

            "C10_BANK_ACCOUNTING"

        );

        check(

            total_cycles * 64'd101 ==

            enabled_bit_events +
            suppressed_bit_events,

            "C11_BIT_ACCOUNTING"

        );

        check(

            suppressed_bank_events ==

            ((total_cycles - capture_cycles) * 64'd4) +

            resource_saved_events +
            data_saved_events,

            "C12_SAVINGS_DECOMPOSITION"

        );

        // =====================================
        // FINAL SUMMARY
        // =====================================

        $display("==============================");
        $display(" ADAPTIVE PMU SUMMARY");
        $display("==============================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("Source Cycles     : %0d",
                 total_cycles);

        $display("Possible Events   : %0d",
                 possible_bank_events);

        $display("Enabled Events    : %0d",
                 enabled_bank_events);

        $display("Suppressed Events : %0d",
                 suppressed_bank_events);

        $display("Resource Saved    : %0d",
                 resource_saved_events);

        $display("Data Saved        : %0d",
                 data_saved_events);

        $display("==============================");

        if (fail_count != 0)

            $fatal(1, "ADAPTIVE PMU FAILED");

        $display("ADAPTIVE PMU PASSED");

        $finish;

    end

    initial begin

        #100000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

