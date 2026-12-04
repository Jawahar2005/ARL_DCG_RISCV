
`timescale 1ns/1ps

module riscv_uvm_stage1_tb;

    import uvm_pkg::*;

    `include "uvm_macros.svh"

    import riscv_uvm_pkg::*;

    // Replaced automatically before compilation.

    import rv32i_reference_pkg::*;

    logic clk = 0;

    always #5 clk = ~clk;

    riscv_uvm_if vif(clk);

    riscv_control_item control_item;

    riscv_retire_item retire_item;

    riscv_retire_item cloned_item;

    riscv_power_item power_item;

    rv32i_retire_t packet;

    int passed = 0;
    int failed = 0;

    int operation_hits [0:3];

    int csv_fd;

    // ==========================================
    // CHECK HELPER
    // ==========================================

    task automatic check(

        input logic condition,

        input string message

    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            $error("FAIL: %s", message);

        end

    endtask

    // ==========================================
    // MAIN VERIFICATION
    // ==========================================

    initial begin

        vif.rst_n = 0;
        vif.halt_req = 0;
        vif.test_en = 0;

        $display("====================================");
        $display(" UVM STAGE 1 TRANSACTION VERIFICATION");
        $display("====================================");

        // ======================================
        // TEST 1: FACTORY CREATION
        // ======================================

        control_item =
            riscv_control_item::type_id::create(
                "control_item"
            );

        retire_item =
            riscv_retire_item::type_id::create(
                "retire_item"
            );

        power_item =
            riscv_power_item::type_id::create(
                "power_item"
            );

        if (control_item == null ||
            retire_item == null ||
            power_item == null)

            $fatal(1, "UVM factory creation failed");

        check(control_item != null,
              "Control transaction created");

        check(retire_item != null,
              "Retirement transaction created");

        check(power_item != null,
              "Power transaction created");

        // ======================================
        // TEST 2: RANDOMIZATION
        // ======================================

        foreach (operation_hits[i])

            operation_hits[i] = 0;

        repeat (1000) begin

            if (!control_item.randomize())

                $fatal(1, "Randomization failed");

            check(1'b1, "Randomization succeeded");

            operation_hits[
                int'(control_item.operation)
            ]++;

            check(

                control_item.duration_cycles
                    inside {[1:100]},

                "Global duration constraint"

            );

            case (control_item.operation)

                CTRL_RESET:

                    check(

                        control_item.duration_cycles
                            inside {[3:10]},

                        "Reset duration constraint"

                    );

                CTRL_RUN:

                    check(

                        control_item.duration_cycles
                            inside {[1:100]},

                        "Run duration constraint"

                    );

                CTRL_HALT:

                    check(

                        control_item.duration_cycles
                            inside {[1:50]},

                        "Halt duration constraint"

                    );

                CTRL_TEST_BYPASS:

                    check(

                        control_item.duration_cycles
                            inside {[1:20]},

                        "Test bypass duration constraint"

                    );

                default:

                    check(0, "Invalid operation");

            endcase

        end

        foreach (operation_hits[i]) begin

            check(

                operation_hits[i] > 0,

                $sformatf(
                    "Operation %0d exercised",
                    i
                )

            );

            $display(

                "Operation %0d hits=%0d",

                i,
                operation_hits[i]

            );

        end

        // ======================================
        // TEST 3: PACKET CONVERSION
        // ======================================

        packet = '0;

        packet.valid = 1;
        packet.order = 64'd15;

        packet.pc = 32'h00000040;

        packet.instr = 32'h00500093;

        packet.next_pc = 32'h00000044;

        packet.reg_write = 1;

        packet.rd = 5'd1;

        packet.rd_data = 32'd5;

        retire_item.from_packet(packet);

        retire_item.power_mode = 3'd4;

        retire_item.reset_epoch = 0;

        retire_item.sample_time = $time;

        check(

            retire_item.to_packet() === packet,

            "Retirement packet round trip"

        );

        check(

            retire_item.matches_packet(packet),

            "Architectural packet matches"

        );

        check(

            !retire_item.has_unknown(),

            "Known retirement packet"

        );

        // ======================================
        // TEST 4: TRANSACTION CLONING
        // ======================================

        if (!$cast(
            cloned_item,
            retire_item.clone()
        ))

            $fatal(1, "Clone cast failed");

        check(

            cloned_item != null,

            "Retirement transaction cloned"

        );

        check(

            cloned_item != retire_item,

            "Clone is independent object"

        );

        check(

            cloned_item.to_packet() ===
            retire_item.to_packet(),

            "Cloned packet matches original"

        );

        check(

            cloned_item.compare(retire_item),

            "UVM transaction comparison"

        );

        // ======================================
        // TEST 5: MISMATCH DETECTION
        // ======================================

        cloned_item.rd_data = 32'd99;

        check(

            !cloned_item.matches_packet(packet),

            "Incorrect register value detected"

        );

        check(

            retire_item.rd_data === 32'd5,

            "Original transaction unchanged"

        );

        // ======================================
        // TEST 6: UNKNOWN DETECTION
        // ======================================

        cloned_item.rd_data = 32'hxxxxxxxx;

        check(

            cloned_item.has_unknown(),

            "Unknown architectural value detected"

        );

        check(

            !cloned_item.matches_packet(packet),

            "Unknown packet rejected"

        );

        // ======================================
        // TEST 7: POWER TRANSACTION
        // ======================================

        // Previously measured D4 values.

        power_item.power_mode = 3'd4;

        power_item.cycle_count = 281;

        power_item.instruction_count = 253;

        power_item.stall_count = 0;

        power_item.redirect_count = 13;

        power_item.possible_bank_edges = 1124;

        power_item.actual_bank_edges = 546;

        power_item.suppressed_bank_edges = 578;

        power_item.possible_bit_edges = 28381;

        power_item.actual_bit_edges = 14151;

        power_item.suppressed_bit_edges = 14230;

        check(

            power_item.counters_valid(),

            "Power counter conservation"

        );

        check(

            power_item.get_cpi() > 1.1106 &&
            power_item.get_cpi() < 1.1108,

            "CPI calculation"

        );

        check(

            power_item.get_ipc() > 0.9003 &&
            power_item.get_ipc() < 0.9004,

            "IPC calculation"

        );

        check(

            power_item.get_bank_suppression()
                > 51.42 &&

            power_item.get_bank_suppression()
                < 51.43,

            "Bank suppression calculation"

        );

        check(

            power_item.get_bit_suppression()
                > 50.13 &&

            power_item.get_bit_suppression()
                < 50.15,

            "Weighted bit suppression calculation"

        );

        $display(

            "POWER TRANSACTION: %s",

            power_item.convert2string()

        );

        // ======================================
        // TEST 8: INVALID COUNTER DETECTION
        // ======================================

        power_item.actual_bank_edges = 1200;

        check(

            !power_item.counters_valid(),

            "Invalid bank counter detected"

        );

        power_item.actual_bank_edges = 546;

        power_item.suppressed_bank_edges = 100;

        check(

            !power_item.counters_valid(),

            "Incorrect suppression count detected"

        );

        power_item.suppressed_bank_edges = 578;

        power_item.actual_bit_edges = 'x;

        check(

            !power_item.counters_valid(),

            "Unknown counter detected"

        );

        power_item.actual_bit_edges = 14151;

        // ======================================
        // TEST 9: ZERO DENOMINATOR HANDLING
        // ======================================

        power_item.cycle_count = 0;

        power_item.instruction_count = 0;

        power_item.possible_bank_edges = 0;

        power_item.actual_bank_edges = 0;

        power_item.suppressed_bank_edges = 0;

        power_item.possible_bit_edges = 0;

        power_item.actual_bit_edges = 0;

        power_item.suppressed_bit_edges = 0;

        check(

            power_item.get_cpi() == 0.0,

            "Zero instruction CPI handling"

        );

        check(

            power_item.get_ipc() == 0.0,

            "Zero cycle IPC handling"

        );

        check(

            power_item.get_bank_suppression()
                == 0.0,

            "Zero bank denominator handling"

        );

        check(

            power_item.get_bit_suppression()
                == 0.0,

            "Zero bit denominator handling"

        );

        check(

            power_item.counters_valid(),

            "All-zero counters valid"

        );

        // ======================================
        // SAVE CSV REPORT
        // ======================================

        csv_fd = $fopen(

            "../reports/uvm/results/uvm_stage1_results.csv",

            "w"

        );

        if (csv_fd == 0)

            $fatal(1, "Cannot open UVM results CSV");

        $fdisplay(csv_fd, "Metric,Value");

        $fdisplay(
            csv_fd,
            "Randomized_Transactions,1000"
        );

        foreach (operation_hits[i])

            $fdisplay(
                csv_fd,
                "Operation_%0d_Hits,%0d",
                i,
                operation_hits[i]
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
        $display(" UVM STAGE 1 VERIFICATION SUMMARY");
        $display("====================================");

        $display(
            "Randomized transactions : 1000"
        );

        $display(
            "Total checks            : %0d",
            passed + failed
        );

        $display(
            "Passed                  : %0d",
            passed
        );

        $display(
            "Failed                  : %0d",
            failed
        );

        if (failed == 0) begin

            $display(
                "UVM STAGE 1 VERIFICATION PASSED"
            );

            $finish;

        end

        else

            $fatal(
                1,
                "UVM STAGE 1 VERIFICATION FAILED"
            );

    end

endmodule

