
`timescale 1ns/1ps

module rv32i_halt_resume_tb;

    import rv32i_reference_pkg::*;

    localparam int NUM_MODES = 5;

    logic clk = 0;
    logic rst_n = 0;
    logic halt_req = 0;
    logic test_en = 0;

    logic fault_rst_n = 0;
    logic fault_halt_req = 0;

    always #5 clk = ~clk;

    int passed = 0;
    int failed = 0;
    int halt_operations = 0;
    int completed_runs = 0;
    int csv_fd;

    bit monitoring = 0;

    // Processor outputs.

    wire halted [0:4];
    wire fault_halted [0:4];

    wire [31:0] current_pc [0:4];

    wire [63:0] instruction_count [0:4];

    wire [63:0] bank_edges [0:4];

    wire [63:0] bit_edges [0:4];

    wire [3:0] gated_clocks [0:4];

    wire rv32i_retire_t trace [0:4];

    // Fault recovery processor outputs.

    wire fault_state [0:4];
    wire fault_retire_valid [0:4];
    wire [63:0] fault_instruction_count [0:4];

    // Independent reference models.

    rv32i_reference_model model [0:4];

    int compared_packets [0:4];

    bit completed [0:4];

    logic [31:0] saved_pc [0:4];

    logic [63:0] saved_count [0:4];

    logic [63:0] saved_bank_edges [0:4];

    logic [63:0] saved_bit_edges [0:4];

    // ==========================================
    // PROCESSOR INSTANTIATION
    // ==========================================

    generate

        for (genvar m = 0; m < NUM_MODES; m++)
        begin : gen_core

            localparam logic [2:0] MODE = m;

            riscv_core_low_power #(

                .RESET_PC(32'h00000000),
                .IMEM_DEPTH(1024),
                .DMEM_BYTES(4096),

                .INIT_FILE(
                    "../programs/hex/rv32i_full_test.hex"
                ),

                .POWER_MODE(MODE),
                .ENABLE_POWER_COUNTERS(1'b1)

            ) dut (

                .clk(clk),
                .rst_n(rst_n),
                .halt_req(halt_req),
                .test_en(test_en),

                .halted(halted[m]),
                .fault_halted(fault_halted[m]),
                .current_pc(current_pc[m]),

                .retire_valid(trace[m].valid),
                .retire_order(trace[m].order),
                .retire_pc(trace[m].pc),
                .retire_instr(trace[m].instr),
                .retire_next_pc(trace[m].next_pc),

                .retire_reg_write(trace[m].reg_write),
                .retire_rd(trace[m].rd),
                .retire_rd_data(trace[m].rd_data),

                .retire_mem_read(trace[m].mem_read),
                .retire_mem_write(trace[m].mem_write),
                .retire_mem_addr(trace[m].mem_addr),
                .retire_mem_wdata(trace[m].mem_wdata),
                .retire_mem_rdata(trace[m].mem_rdata),
                .retire_mem_rmask(trace[m].mem_rmask),
                .retire_mem_wmask(trace[m].mem_wmask),

                .instruction_count(instruction_count[m])

            );

            assign bank_edges[m] =
                dut.u_cgu.actual_bank_edges;

            assign bit_edges[m] =
                dut.u_cgu.actual_bit_edges;

            assign gated_clocks[m] = {

                dut.u_cgu.rs1_clk,
                dut.u_cgu.rs2_clk,
                dut.u_cgu.imm_clk,
                dut.u_cgu.rd_clk

            };

            // Separate processor for fault recovery.

            riscv_core_low_power #(

                .RESET_PC(32'h00000000),
                .IMEM_DEPTH(1024),
                .DMEM_BYTES(4096),

                .INIT_FILE(
                    "../programs/hex/fault_tests/fault_01.hex"
                ),

                .POWER_MODE(MODE),
                .ENABLE_POWER_COUNTERS(1'b1)

            ) fault_dut (

                .clk(clk),
                .rst_n(fault_rst_n),
                .halt_req(fault_halt_req),
                .test_en(1'b0),

                .fault_halted(fault_state[m]),

                .retire_valid(
                    fault_retire_valid[m]
                ),

                .instruction_count(
                    fault_instruction_count[m]
                )

            );

        end

    endgenerate

    // ==========================================
    // CHECK HELPER
    // ==========================================

    task automatic check(

        input logic condition,
        input int mode,
        input string message

    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            $error(
                "D%0d time=%0t FAIL: %s",
                mode,
                $time,
                message
            );

        end

    endtask

    // ==========================================
    // INDEPENDENT RETIREMENT COMPARISON
    // ==========================================

    always @(posedge clk) begin

        if (rst_n && monitoring) begin

            for (int m = 0; m < NUM_MODES; m++)
            begin

                check(
                    fault_halted[m] === 1'b0,
                    m,
                    "No unexpected processor fault"
                );

                if (halt_req) begin

                    check(
                        trace[m].valid === 1'b0,
                        m,
                        "No retirement while halted"
                    );

                    check(
                        trace[m].reg_write === 1'b0,
                        m,
                        "No register write packet while halted"
                    );

                    check(
                        trace[m].mem_write === 1'b0,
                        m,
                        "No memory write packet while halted"
                    );

                end

                if (trace[m].valid &&
                    !completed[m]) begin

                    automatic rv32i_retire_t expected;

                    expected = model[m].step();

                    compared_packets[m]++;

                    check(
                        !model[m].faulted,
                        m,
                        "Reference model remains legal"
                    );

                    check(
                        !$isunknown(trace[m]),
                        m,
                        "Retirement packet contains no X"
                    );

                    check(
                        trace[m] === expected,
                        m,
                        $sformatf(
                            "Reference packet comparison PC=%08h",
                            trace[m].pc
                        )
                    );

                    if (trace[m].reg_write &&
                        trace[m].rd == 5'd31 &&
                        trace[m].rd_data == 32'd1 &&
                        trace[m].pc == 32'h00000400)
                    begin

                        completed[m] = 1;

                    end

                end

            end

        end

    end

    // ==========================================
    // RESET AND REFERENCE REINITIALIZATION
    // ==========================================

    task automatic reset_processors(

        input bit keep_halted

    );

        @(negedge clk);

        #1ns;

        monitoring = 0;

        halt_req = keep_halted;

        test_en = 0;

        rst_n = 0;

        repeat (3) @(negedge clk);

        #1ns;

        for (int m = 0; m < NUM_MODES; m++)
        begin

            model[m].reset();

            compared_packets[m] = 0;

            completed[m] = 0;

            check(
                instruction_count[m] === 64'd0,
                m,
                "Retirement counter reset"
            );

            check(
                current_pc[m] === 32'd0,
                m,
                "Program counter reset"
            );

            check(
                fault_halted[m] === 1'b0,
                m,
                "Fault state cleared by reset"
            );

            check(
                trace[m].valid === 1'b0,
                m,
                "Retirement disabled during reset"
            );

            check(
                bank_edges[m] === 64'd0,
                m,
                "Bank edge counter reset"
            );

            check(
                bit_edges[m] === 64'd0,
                m,
                "Bit edge counter reset"
            );

        end

        rst_n = 1;

        monitoring = 1;

    endtask

    // ==========================================
    // WAIT FOR RETIREMENT PROGRESS
    // ==========================================

    task automatic wait_for_retired(

        input int target

    );

        bit reached;

        reached = 0;

        for (int c = 0; c < 1000; c++) begin

            @(negedge clk);

            #1ns;

            reached = 1;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                if (compared_packets[m] < target)

                    reached = 0;

            end

            if (reached)

                break;

        end

        if (!reached)

            $fatal(
                1,
                "Timeout waiting for retirement target %0d",
                target
            );

    endtask

    // ==========================================
    // HALT AND STATE RETENTION TEST
    // ==========================================

    task automatic perform_halt(

        input int hold_cycles,
        input bit force_test_clock

    );

        @(negedge clk);

        #1ns;

        halt_req = 1;

        test_en = force_test_clock;

        halt_operations++;

        // Allow halt controls to settle.

        #1ns;

        for (int m = 0; m < NUM_MODES; m++)
        begin

            saved_pc[m] = current_pc[m];

            saved_count[m] =
                instruction_count[m];

            saved_bank_edges[m] =
                bank_edges[m];

            saved_bit_edges[m] =
                bit_edges[m];

        end

        repeat (hold_cycles) begin

            @(posedge clk);

            #1ns;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                check(
                    halted[m] === 1'b1,
                    m,
                    "External halt acknowledged"
                );

                check(
                    current_pc[m] === saved_pc[m],
                    m,
                    "PC retained during halt"
                );

                check(
                    instruction_count[m] ===
                    saved_count[m],
                    m,
                    "Retirement counter retained"
                );

                if ((m == 0) || force_test_clock)
                begin

                    check(
                        gated_clocks[m] === 4'b1111,
                        m,
                        "All clocks propagate in bypass"
                    );

                end

                else begin

                    check(
                        gated_clocks[m] === 4'b0000,
                        m,
                        "All payload clocks suppressed"
                    );

                end

            end

        end

        @(negedge clk);

        #1ns;

        for (int m = 0; m < NUM_MODES; m++)
        begin

            if ((m == 0) || force_test_clock)
            begin

                check(
                    bank_edges[m] -
                    saved_bank_edges[m] ==
                    64'd4 * hold_cycles,
                    m,
                    "Expected bypass bank edges"
                );

                check(
                    bit_edges[m] -
                    saved_bit_edges[m] ==
                    64'd101 * hold_cycles,
                    m,
                    "Expected bypass bit edges"
                );

            end

            else begin

                check(
                    bank_edges[m] ===
                    saved_bank_edges[m],
                    m,
                    "No bank clock edges during halt"
                );

                check(
                    bit_edges[m] ===
                    saved_bit_edges[m],
                    m,
                    "No weighted bit edges during halt"
                );

            end

        end

        $display(
            "HALT OPERATION %0d cycles=%0d test_en=%0b",
            halt_operations,
            hold_cycles,
            force_test_clock
        );

        halt_req = 0;

        test_en = 0;

        #1ns;

        for (int m = 0; m < NUM_MODES; m++)
        begin

            check(
                halted[m] === 1'b0,
                m,
                "Processor released from external halt"
            );

        end

    endtask

    // ==========================================
    // COMPLETE FULL PROGRAM
    // ==========================================

    task automatic finish_program();

        bit all_done;

        all_done = 0;

        for (int c = 0; c < 1000; c++) begin

            @(negedge clk);

            #1ns;

            all_done = 1;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                if (!completed[m])

                    all_done = 0;

            end

            if (all_done)

                break;

        end

        if (!all_done)

            $fatal(
                1,
                "Program completion timeout"
            );

        for (int m = 0; m < NUM_MODES; m++)
        begin

            check(
                compared_packets[m] == 253,
                m,
                "Exactly 253 retirement packets"
            );

            check(
                model[m].retired_count == 253,
                m,
                "Reference retirement count"
            );

            check(
                instruction_count[m] == 253,
                m,
                "Hardware retirement count"
            );

            check(
                model[m].regs[31] == 32'd1,
                m,
                "Program success marker"
            );

            check(
                model[m].regs[0] == 32'd0,
                m,
                "Architectural x0 preserved"
            );

            check(
                model[m].pc == 32'h00000404,
                m,
                "Correct final reference PC"
            );

        end

        completed_runs++;

        monitoring = 0;

        halt_req = 1;

        $display(
            "FULL PROGRAM RUN %0d PASSED COMPLETION",
            completed_runs
        );

    endtask

    // ==========================================
    // STICKY FAULT RECOVERY
    // ==========================================

    task automatic wait_for_fault();

        bit all_faulted;

        all_faulted = 0;

        for (int c = 0; c < 50; c++) begin

            @(negedge clk);

            #1ns;

            all_faulted = 1;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                if (fault_state[m] !== 1'b1)

                    all_faulted = 0;

            end

            if (all_faulted)

                break;

        end

        if (!all_faulted)

            $fatal(1, "Fault recovery test timeout");

        for (int m = 0; m < NUM_MODES; m++)
        begin

            check(
                fault_instruction_count[m] == 3,
                m,
                "Three older instructions retire"
            );

        end

    endtask

    task automatic test_fault_recovery();

        @(negedge clk);

        #1ns;

        fault_rst_n = 1;

        fault_halt_req = 0;

        wait_for_fault();

        // External halt toggling must not
        // clear an accepted processor fault.

        fault_halt_req = 1;

        repeat (3) @(negedge clk);

        #1ns;

        fault_halt_req = 0;

        repeat (5) begin

            @(negedge clk);

            #1ns;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                check(
                    fault_state[m] === 1'b1,
                    m,
                    "External resume cannot clear fault"
                );

                check(
                    fault_retire_valid[m] === 1'b0,
                    m,
                    "No retirement after sticky fault"
                );

                check(
                    fault_instruction_count[m] == 3,
                    m,
                    "Fault retirement counter retained"
                );

            end

        end

        // Reset clears the sticky fault.

        fault_rst_n = 0;

        repeat (3) @(negedge clk);

        #1ns;

        for (int m = 0; m < NUM_MODES; m++)
        begin

            check(
                fault_state[m] === 1'b0,
                m,
                "Reset clears sticky fault"
            );

            check(
                fault_instruction_count[m] === 64'd0,
                m,
                "Fault processor counter reset"
            );

        end

        fault_rst_n = 1;

        // The same illegal program should
        // restart and fault again correctly.

        wait_for_fault();

        $display("STICKY FAULT RECOVERY TEST COMPLETED");

    endtask

    // ==========================================
    // MAIN TEST SEQUENCE
    // ==========================================

    initial begin

        $display("====================================");
        $display(" RV32I HALT RESUME RESET VERIFICATION");
        $display("====================================");

        for (int m = 0; m < NUM_MODES; m++)
        begin

            model[m] = new();

            model[m].load_program(
                "../programs/hex/rv32i_full_test.hex"
            );

            compared_packets[m] = 0;

            completed[m] = 0;

        end

        // Explicit asynchronous reset transitions.

        #1ns;

        rst_n = 1;
        fault_rst_n = 1;

        #1ns;

        rst_n = 0;
        fault_rst_n = 0;

        // ======================================
        // TEST 1: MULTIPLE HALT/RESUME OPERATIONS
        // ======================================

        $display("TEST 1: Multiple halt/resume");

        reset_processors(0);

        wait_for_retired(10);

        perform_halt(5, 0);

        wait_for_retired(25);

        perform_halt(10, 0);

        wait_for_retired(50);

        perform_halt(20, 0);

        wait_for_retired(75);

        perform_halt(1, 0);

        wait_for_retired(100);

        perform_halt(15, 0);

        // Test-enable bypass while halted.

        wait_for_retired(125);

        perform_halt(8, 1);

        wait_for_retired(150);

        perform_halt(12, 0);

        finish_program();

        // ======================================
        // TEST 2: RESET DURING EXECUTION
        // ======================================

        $display("TEST 2: Reset during execution");

        reset_processors(0);

        wait_for_retired(40);

        reset_processors(0);

        finish_program();

        // ======================================
        // TEST 3: RESET WHILE HALTED
        // ======================================

        $display("TEST 3: Reset while halted");

        reset_processors(0);

        wait_for_retired(60);

        @(negedge clk);

        #1ns;

        halt_req = 1;

        repeat (5) @(negedge clk);

        reset_processors(1);

        repeat (5) begin

            @(negedge clk);

            #1ns;

            for (int m = 0; m < NUM_MODES; m++)
            begin

                check(
                    halted[m] === 1'b1,
                    m,
                    "Remains halted after reset release"
                );

                check(
                    current_pc[m] === 32'd0,
                    m,
                    "Reset PC retained while halted"
                );

                check(
                    instruction_count[m] === 64'd0,
                    m,
                    "No execution while reset-halted"
                );

            end

        end

        halt_req = 0;

        finish_program();

        // ======================================
        // TEST 4: STICKY FAULT RESET RECOVERY
        // ======================================

        $display("TEST 4: Sticky fault recovery");

        test_fault_recovery();

        // ======================================
        // FINAL CHECKS
        // ======================================

        check(
            halt_operations == 7,
            0,
            "All seven halt operations completed"
        );

        check(
            completed_runs == 3,
            0,
            "All three full program runs completed"
        );

        // ======================================
        // CSV REPORT
        // ======================================

        csv_fd = $fopen(
            "../reports/rtl_verification/rv32i_halt_resume_results.csv",
            "w"
        );

        if (csv_fd == 0)

            $fatal(1, "Cannot open halt results CSV");

        $fdisplay(
            csv_fd,
            "Metric,Value"
        );

        $fdisplay(
            csv_fd,
            "Power_Configurations,%0d",
            NUM_MODES
        );

        $fdisplay(
            csv_fd,
            "Halt_Operations,%0d",
            halt_operations
        );

        $fdisplay(
            csv_fd,
            "Completed_Full_Runs,%0d",
            completed_runs
        );

        $fdisplay(
            csv_fd,
            "Total_Checks,%0d",
            passed + failed
        );

        $fdisplay(
            csv_fd,
            "Passed,%0d",
            passed
        );

        $fdisplay(
            csv_fd,
            "Failed,%0d",
            failed
        );

        $fclose(csv_fd);

        // ======================================
        // FINAL SUMMARY
        // ======================================

        $display("====================================");
        $display(" HALT RESUME VERIFICATION SUMMARY");
        $display("====================================");

        $display(
            "Power configurations : %0d",
            NUM_MODES
        );

        $display(
            "Halt operations      : %0d",
            halt_operations
        );

        $display(
            "Completed full runs : %0d",
            completed_runs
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
                "RV32I HALT RESUME RESET VERIFICATION PASSED"
            );

            $finish;

        end

        else

            $fatal(
                1,
                "HALT RESUME RESET VERIFICATION FAILED"
            );

    end

    // Simulation watchdog.

    initial begin

        #100000ns;

        $fatal(1, "Halt/resume simulation timeout");

    end

endmodule

