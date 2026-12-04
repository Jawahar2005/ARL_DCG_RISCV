
`timescale 1ns/1ps

module rv32i_fault_tb;

    localparam int NUM_TESTS = 15;
    localparam int NUM_MODES = 5;

    logic clk = 0;
    logic rst_n = 0;
    logic halt_req = 0;
    logic test_en = 0;

    always #5 clk = ~clk;

    int passed = 0;
    int failed = 0;
    int completed_cases = 0;
    int csv_fd;

    // ==========================================
    // PROCESSOR OUTPUT SIGNALS
    // ==========================================

    wire fault_halted [1:NUM_TESTS][0:NUM_MODES];
    wire halted [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] current_pc
        [1:NUM_TESTS][0:NUM_MODES];

    wire retire_valid
        [1:NUM_TESTS][0:NUM_MODES];

    wire [63:0] retire_order
        [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] retire_pc
        [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] retire_instr
        [1:NUM_TESTS][0:NUM_MODES];

    wire retire_reg_write
        [1:NUM_TESTS][0:NUM_MODES];

    wire [4:0] retire_rd
        [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] retire_rd_data
        [1:NUM_TESTS][0:NUM_MODES];

    wire retire_mem_write
        [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] retire_mem_addr
        [1:NUM_TESTS][0:NUM_MODES];

    wire [31:0] retire_mem_wdata
        [1:NUM_TESTS][0:NUM_MODES];

    wire [3:0] retire_mem_wmask
        [1:NUM_TESTS][0:NUM_MODES];

    wire [63:0] instruction_count
        [1:NUM_TESTS][0:NUM_MODES];

    // ==========================================
    // INDEPENDENT ARCHITECTURAL TRACKING
    // ==========================================

    int retired [1:NUM_TESTS][0:NUM_MODES];
    int stores [1:NUM_TESTS][0:NUM_MODES];
    int reg_writes [1:NUM_TESTS][0:NUM_MODES];
    int fault_events [1:NUM_TESTS][0:NUM_MODES];

    int case_failures [1:NUM_TESTS][0:NUM_MODES];

    bit completed [1:NUM_TESTS][0:NUM_MODES];
    bit previous_fault [1:NUM_TESTS][0:NUM_MODES];

    logic [31:0] shadow_x1
        [1:NUM_TESTS][0:NUM_MODES];

    logic [31:0] shadow_x31
        [1:NUM_TESTS][0:NUM_MODES];

    logic [31:0] shadow_mem0
        [1:NUM_TESTS][0:NUM_MODES];

    logic [31:0] frozen_pc
        [1:NUM_TESTS][0:NUM_MODES];

    // ==========================================
    // CHECK HELPER
    // ==========================================

    task automatic check(
        input logic condition,
        input int test_id,
        input int mode,
        input string message
    );

        if (condition === 1'b1) begin

            passed++;

        end

        else begin

            failed++;

            if ((test_id >= 1) &&
                (test_id <= NUM_TESTS) &&
                (mode >= 0) &&
                (mode < NUM_MODES))

                case_failures[test_id][mode]++;

            $error(
                "F%02d D%0d FAIL: %s",
                test_id,
                mode,
                message
            );

        end

    endtask

    // ==========================================
    // GENERATE 75 PROCESSOR INSTANCES
    // ==========================================

    generate

        for (genvar t = 1; t <= NUM_TESTS; t++)
        begin : gen_test

            localparam string PROGRAM_FILE =
                $sformatf(
                    "../programs/hex/fault_tests/fault_%02d.hex",
                    t
                );

            for (genvar m = 0; m < NUM_MODES; m++)
            begin : gen_mode

                localparam logic [2:0] MODE = m;

                riscv_core_low_power #(

                    .RESET_PC(32'h00000000),
                    .IMEM_DEPTH(1024),
                    .DMEM_BYTES(4096),
                    .INIT_FILE(PROGRAM_FILE),
                    .POWER_MODE(MODE),
                    .ENABLE_POWER_COUNTERS(1'b1)

                ) dut (

                    .clk(clk),
                    .rst_n(rst_n),
                    .halt_req(halt_req),
                    .test_en(test_en),

                    .halted(halted[t][m]),

                    .fault_halted(
                        fault_halted[t][m]
                    ),

                    .current_pc(
                        current_pc[t][m]
                    ),

                    .retire_valid(
                        retire_valid[t][m]
                    ),

                    .retire_order(
                        retire_order[t][m]
                    ),

                    .retire_pc(
                        retire_pc[t][m]
                    ),

                    .retire_instr(
                        retire_instr[t][m]
                    ),

                    .retire_reg_write(
                        retire_reg_write[t][m]
                    ),

                    .retire_rd(
                        retire_rd[t][m]
                    ),

                    .retire_rd_data(
                        retire_rd_data[t][m]
                    ),

                    .retire_mem_write(
                        retire_mem_write[t][m]
                    ),

                    .retire_mem_addr(
                        retire_mem_addr[t][m]
                    ),

                    .retire_mem_wdata(
                        retire_mem_wdata[t][m]
                    ),

                    .retire_mem_wmask(
                        retire_mem_wmask[t][m]
                    ),

                    .instruction_count(
                        instruction_count[t][m]
                    )

                );

            end

        end

    endgenerate

    // ==========================================
    // RETIREMENT MONITOR
    // ==========================================

    always @(posedge clk) begin

        if (rst_n) begin

            for (int t = 1; t <= NUM_TESTS; t++)
            begin

                for (int m = 0; m < NUM_MODES; m++)
                begin

                    // Check sticky fault behavior.

                    if (previous_fault[t][m]) begin

                        check(
                            fault_halted[t][m] === 1'b1,
                            t, m,
                            "Fault remains sticky"
                        );

                        check(
                            retire_valid[t][m] === 1'b0,
                            t, m,
                            "No retirement after fault"
                        );

                        check(
                            current_pc[t][m] ===
                            frozen_pc[t][m],
                            t, m,
                            "PC remains frozen"
                        );

                        check(
                            retire_reg_write[t][m] === 1'b0,
                            t, m,
                            "No register write packet after fault"
                        );

                        check(
                            retire_mem_write[t][m] === 1'b0,
                            t, m,
                            "No memory write packet after fault"
                        );

                    end

                    // Detect first accepted fault.

                    if (fault_halted[t][m] &&
                        !previous_fault[t][m]) begin

                        fault_events[t][m]++;

                        frozen_pc[t][m] =
                            current_pc[t][m];

                        check(
                            t <= 12,
                            t, m,
                            "Fault expected in this case"
                        );

                        check(
                            retire_valid[t][m] === 1'b0,
                            t, m,
                            "No retirement during fault halt"
                        );

                        if (!completed[t][m]) begin

                            completed[t][m] = 1;
                            completed_cases++;

                        end

                    end

                    previous_fault[t][m] =
                        fault_halted[t][m];

                    // Continue checking safe cases
                    // after the completion marker.

                    if ((t >= 13) &&
                        completed[t][m]) begin

                        check(
                            fault_halted[t][m] === 1'b0,
                            t, m,
                            "Safe case remains fault free"
                        );

                        check(
                            retire_reg_write[t][m] === 1'b0,
                            t, m,
                            "No register write after completion"
                        );

                        check(
                            retire_mem_write[t][m] === 1'b0,
                            t, m,
                            "No store after completion"
                        );

                        if (retire_valid[t][m]) begin

                            check(
                                retire_pc[t][m] === 32'h1C,
                                t, m,
                                "Terminal loop retirement PC"
                            );

                        end

                    end

                    // Track retirement until completion.

                    if (retire_valid[t][m] &&
                        !completed[t][m]) begin

                        check(
                            retire_order[t][m] ==
                            retired[t][m],
                            t, m,
                            "Sequential retirement order"
                        );

                        if (t <= 12) begin

                            check(
                                retire_pc[t][m] < 32'd12,
                                t, m,
                                "Faulting or younger instruction cannot retire"
                            );

                        end

                        // Wrong-path instructions must
                        // never appear in retirement.

                        if ((t == 13) || (t == 14)) begin

                            check(
                                (retire_pc[t][m] != 32'h10) &&
                                (retire_pc[t][m] != 32'h14),
                                t, m,
                                "Wrong-path instruction suppressed"
                            );

                        end

                        retired[t][m]++;

                        if (retire_reg_write[t][m]) begin

                            reg_writes[t][m]++;

                            if (retire_rd[t][m] == 5'd1)

                                shadow_x1[t][m] =
                                    retire_rd_data[t][m];

                            if (retire_rd[t][m] == 5'd31)

                                shadow_x31[t][m] =
                                    retire_rd_data[t][m];

                        end

                        if (retire_mem_write[t][m]) begin

                            stores[t][m]++;

                            check(
                                retire_mem_addr[t][m] ==
                                32'd0,
                                t, m,
                                "Only initial store permitted"
                            );

                            check(
                                retire_mem_wmask[t][m] ==
                                4'b1111,
                                t, m,
                                "Initial store byte mask"
                            );

                            check(
                                retire_mem_wdata[t][m] ==
                                32'd85,
                                t, m,
                                "Initial store data"
                            );

                            shadow_mem0[t][m] =
                                retire_mem_wdata[t][m];

                        end

                        // Safe cases complete at x31=1.

                        if ((t >= 13) &&
                            retire_reg_write[t][m] &&
                            (retire_rd[t][m] == 5'd31) &&
                            (retire_rd_data[t][m] == 32'd1))
                        begin

                            completed[t][m] = 1;
                            completed_cases++;

                        end

                    end

                end

            end

        end

    end

    // ==========================================
    // MAIN TEST CONTROLLER
    // ==========================================

    initial begin

        foreach (retired[t,m]) begin

            retired[t][m] = 0;
            stores[t][m] = 0;
            reg_writes[t][m] = 0;
            fault_events[t][m] = 0;
            case_failures[t][m] = 0;

            completed[t][m] = 0;
            previous_fault[t][m] = 0;

            shadow_x1[t][m] = 0;
            shadow_x31[t][m] = 0;
            shadow_mem0[t][m] = 0;
            frozen_pc[t][m] = 0;

        end

        $display("====================================");
        $display(" RV32I PROCESSOR FAULT VERIFICATION");
        $display("====================================");

        // Explicit reset transition.

        #1ns;
        rst_n = 1;

        #1ns;
        rst_n = 0;

        repeat (3) @(negedge clk);

        #1ns;
        rst_n = 1;

        // Bounded completion wait.

        for (int cycle = 0; cycle < 100; cycle++)
        begin

            @(negedge clk);

            if (completed_cases ==
                NUM_TESTS * NUM_MODES)

                break;

        end

        // Additional cycles verify sticky halt.

        repeat (10) @(negedge clk);

        csv_fd = $fopen(
            "../reports/rtl_verification/rv32i_fault_results.csv",
            "w"
        );

        if (csv_fd == 0)

            $fatal(1, "Cannot open fault results CSV");

        $fdisplay(
            csv_fd,
            "Test,Mode,Expected_Fault,Actual_Fault,Retired,Stores,Register_Writes,Fault_Events,X1,X31,Memory0,Status"
        );

        // ======================================
        // FINAL PER-CASE VERIFICATION
        // ======================================

        for (int t = 1; t <= NUM_TESTS; t++)
        begin

            for (int m = 0; m < NUM_MODES; m++)
            begin

                check(
                    completed[t][m],
                    t, m,
                    "Scenario completed"
                );

                check(
                    stores[t][m] == 1,
                    t, m,
                    "Exactly one architectural store"
                );

                check(
                    shadow_mem0[t][m] == 32'd85,
                    t, m,
                    "Initial memory value preserved"
                );

                check(
                    shadow_x1[t][m] ==
                    (((t == 8) || (t == 9))
                        ? 32'd4096 : 32'd100),
                    t, m,
                    "Initial x1 value preserved"
                );

                if (t <= 12) begin

                    check(
                        fault_halted[t][m] === 1'b1,
                        t, m,
                        "Fault halt asserted"
                    );

                    check(
                        halted[t][m] === 1'b1,
                        t, m,
                        "Processor halted"
                    );

                    check(
                        retired[t][m] == 3,
                        t, m,
                        "Exactly three older instructions retire"
                    );

                    check(
                        instruction_count[t][m] == 3,
                        t, m,
                        "Hardware retirement counter"
                    );

                    check(
                        reg_writes[t][m] == 2,
                        t, m,
                        "No faulting register write"
                    );

                    check(
                        shadow_x31[t][m] == 0,
                        t, m,
                        "Younger success marker suppressed"
                    );

                    check(
                        fault_events[t][m] == 1,
                        t, m,
                        "Exactly one accepted fault"
                    );

                end

                else begin

                    check(
                        fault_halted[t][m] === 1'b0,
                        t, m,
                        "No wrong-path or false fault"
                    );

                    check(
                        fault_events[t][m] == 0,
                        t, m,
                        "No fault event"
                    );

                    check(
                        shadow_x31[t][m] == 1,
                        t, m,
                        "Success marker reached"
                    );

                    check(
                        retired[t][m] ==
                        ((t == 15) ? 7 : 5),
                        t, m,
                        "Correct retirement sequence length"
                    );

                    check(
                        reg_writes[t][m] == 3,
                        t, m,
                        "Correct architectural writes"
                    );

                end

                // Compare against D0 configuration.

                if (m != 0) begin

                    check(
                        retired[t][m] == retired[t][0],
                        t, m,
                        "Retirement count matches D0"
                    );

                    check(
                        stores[t][m] == stores[t][0],
                        t, m,
                        "Store count matches D0"
                    );

                    check(
                        shadow_x1[t][m] ==
                        shadow_x1[t][0],
                        t, m,
                        "x1 matches D0"
                    );

                    check(
                        shadow_x31[t][m] ==
                        shadow_x31[t][0],
                        t, m,
                        "x31 matches D0"
                    );

                    check(
                        fault_halted[t][m] ===
                        fault_halted[t][0],
                        t, m,
                        "Fault state matches D0"
                    );

                end

                $display(
                    "F%02d D%0d fault=%0b retired=%0d stores=%0d status=%s",
                    t,
                    m,
                    fault_halted[t][m],
                    retired[t][m],
                    stores[t][m],
                    (case_failures[t][m] == 0)
                        ? "PASS" : "FAIL"
                );

                $fdisplay(
                    csv_fd,
                    "F%02d,D%0d,%0d,%0b,%0d,%0d,%0d,%0d,%08h,%08h,%08h,%s",
                    t,
                    m,
                    (t <= 12),
                    fault_halted[t][m],
                    retired[t][m],
                    stores[t][m],
                    reg_writes[t][m],
                    fault_events[t][m],
                    shadow_x1[t][m],
                    shadow_x31[t][m],
                    shadow_mem0[t][m],
                    (case_failures[t][m] == 0)
                        ? "PASS" : "FAIL"
                );

            end

        end

        $fclose(csv_fd);

        check(
            completed_cases == NUM_TESTS * NUM_MODES,
            0, 0,
            "All 75 scenarios completed"
        );

        // ======================================
        // FINAL SUMMARY
        // ======================================

        $display("====================================");
        $display(" RV32I FAULT VERIFICATION SUMMARY");
        $display("====================================");

        $display(
            "Fault test programs : %0d",
            NUM_TESTS
        );

        $display(
            "Power configurations: %0d",
            NUM_MODES
        );

        $display(
            "Total scenarios     : %0d",
            NUM_TESTS * NUM_MODES
        );

        $display(
            "Completed scenarios : %0d",
            completed_cases
        );

        $display(
            "Total checks        : %0d",
            passed + failed
        );

        $display(
            "Passed              : %0d",
            passed
        );

        $display(
            "Failed              : %0d",
            failed
        );

        if (failed == 0) begin

            $display(
                "RV32I FAULT VERIFICATION PASSED"
            );

            $finish;

        end

        else begin

            $fatal(
                1,
                "RV32I FAULT VERIFICATION FAILED"
            );

        end

    end

    // ==========================================
    // SIMULATION WATCHDOG
    // ==========================================

    initial begin

        #10000ns;

        $fatal(
            1,
            "Fault verification timeout"
        );

    end

endmodule

