
`timescale 1ns/1ps

module rv32i_reference_model_tb;

    import rv32i_reference_pkg::*;

    rv32i_reference_model model;

    rv32i_retire_t txn;

    int passed = 0;
    int failed = 0;

    int steps;

    bit completed;

    // ==========================================
    // CHECK TASK
    // ==========================================

    task automatic check(
        input logic condition,
        input string message
    );

        if (condition === 1'b1) begin

            passed++;

            $display("PASS: %s", message);

        end

        else begin

            failed++;

            $error("FAIL: %s", message);

        end

    endtask

    // ==========================================
    // MAIN VERIFICATION
    // ==========================================

    initial begin

        model = new();

        $display("====================================");
        $display(" RV32I REFERENCE MODEL VERIFICATION");
        $display("====================================");

        // ======================================
        // TEST 1: RESET STATE
        // ======================================

        check(
            model.pc == 0,
            "Reset PC"
        );

        check(
            model.retired_count == 0,
            "Reset retirement count"
        );

        check(
            !model.faulted,
            "Reset fault state"
        );

        for (int i = 0; i < 32; i++)

            check(
                model.regs[i] == 0,
                $sformatf("Reset x%0d", i)
            );

        // ======================================
        // TEST 2: KNOWN MACHINE CODE
        // Independent of encoder package
        // ======================================

        model.imem[0] = 32'h00500093;
        model.imem[1] = 32'h00A00113;
        model.imem[2] = 32'h002081B3;
        model.imem[3] = 32'h00302023;
        model.imem[4] = 32'h00002203;
        model.imem[5] = 32'h06400013;

        // ADDI x1,x0,5

        txn = model.step();

        check(txn.valid, "ADDI valid");

        check(txn.order == 0, "First order");

        check(txn.pc == 0, "First PC");

        check(txn.next_pc == 4, "Sequential PC");

        check(
            txn.reg_write &&
            txn.rd == 1 &&
            txn.rd_data == 5,
            "ADDI x1 result"
        );

        // ADDI x2,x0,10

        txn = model.step();

        check(
            txn.reg_write &&
            txn.rd == 2 &&
            txn.rd_data == 10,
            "ADDI x2 result"
        );

        // ADD x3,x1,x2

        txn = model.step();

        check(
            txn.reg_write &&
            txn.rd == 3 &&
            txn.rd_data == 15,
            "ADD result"
        );

        // SW x3,0(x0)

        txn = model.step();

        check(
            txn.mem_write &&
            !txn.reg_write,
            "Store transaction"
        );

        check(
            txn.mem_addr == 0,
            "Store address"
        );

        check(
            txn.mem_wmask == 4'b1111,
            "Store mask"
        );

        check(
            txn.mem_wdata == 15,
            "Store data"
        );

        check(
            model.dmem[0] == 8'h0F,
            "Physical reference memory update"
        );

        // LW x4,0(x0)

        txn = model.step();

        check(
            txn.mem_read &&
            txn.reg_write,
            "Load transaction"
        );

        check(
            txn.rd == 4 &&
            txn.rd_data == 15,
            "Load result"
        );

        check(
            txn.mem_rmask == 4'b1111,
            "Load mask"
        );

        check(
            txn.mem_rdata == 15,
            "Load memory data"
        );

        // ADDI x0,x0,100

        txn = model.step();

        check(
            !txn.reg_write,
            "Suppress x0 write transaction"
        );

        check(
            model.regs[0] == 0,
            "x0 remains zero"
        );

        check(
            model.retired_count == 6,
            "Six retired instructions"
        );

        // ======================================
        // TEST 3: BYTE AND HALFWORD TRANSACTIONS
        // ======================================

        model.reset();

        // ADDI x1,x0,-128
        model.imem[0] = 32'hF8000093;

        // SB x1,1(x0)
        model.imem[1] = 32'h001000A3;

        // LB x2,1(x0)
        model.imem[2] = 32'h00100103;

        // LBU x3,1(x0)
        model.imem[3] = 32'h00104183;

        // SH x1,2(x0)
        model.imem[4] = 32'h00101123;

        // LH x4,2(x0)
        model.imem[5] = 32'h00201203;

        // LHU x5,2(x0)
        model.imem[6] = 32'h00205283;

        txn = model.step();

        txn = model.step();

        check(
            txn.mem_addr == 0 &&
            txn.mem_wmask == 4'b0010 &&
            txn.mem_wdata == 32'h00008000,
            "Byte store lane alignment"
        );

        txn = model.step();

        check(
            txn.rd_data == 32'hFFFFFF80,
            "Signed byte extension"
        );

        check(
            txn.mem_rmask == 4'b0010 &&
            txn.mem_rdata == 32'h00008000,
            "Byte load transaction alignment"
        );

        txn = model.step();

        check(
            txn.rd_data == 32'h00000080,
            "Unsigned byte extension"
        );

        txn = model.step();

        check(
            txn.mem_wmask == 4'b1100 &&
            txn.mem_wdata == 32'hFF800000,
            "Halfword store lane alignment"
        );

        txn = model.step();

        check(
            txn.rd_data == 32'hFFFFFF80,
            "Signed halfword extension"
        );

        txn = model.step();

        check(
            txn.rd_data == 32'h0000FF80,
            "Unsigned halfword extension"
        );

        check(
            txn.mem_rmask == 4'b1100 &&
            txn.mem_rdata == 32'hFF800000,
            "Halfword load transaction alignment"
        );

        // ======================================
        // TEST 4: ILLEGAL INSTRUCTION
        // ======================================

        model.reset();

        model.imem[0] = 32'hFFFFFFFF;

        txn = model.step();

        check(
            !txn.valid,
            "Illegal instruction does not retire"
        );

        check(
            model.faulted,
            "Illegal instruction fault"
        );

        check(
            model.retired_count == 0,
            "Illegal instruction count unchanged"
        );

        check(
            model.pc == 0,
            "Illegal instruction PC unchanged"
        );

        txn = model.step();

        check(
            !txn.valid,
            "Fault state remains halted"
        );

        // ======================================
        // TEST 5: MISALIGNED LOAD
        // ======================================

        model.reset();

        // LW x1,1(x0)

        model.imem[0] = 32'h00102083;

        txn = model.step();

        check(
            model.faulted,
            "Misaligned load fault"
        );

        check(
            !txn.valid,
            "Misaligned load does not retire"
        );

        check(
            model.regs[1] == 0,
            "Misaligned load no register update"
        );

        // ======================================
        // TEST 6: MISALIGNED STORE
        // ======================================

        model.reset();

        model.regs[1] = 32'h12345678;

        // SW x1,2(x0)

        model.imem[0] = 32'h00102123;

        txn = model.step();

        check(
            model.faulted,
            "Misaligned store fault"
        );

        check(
            !txn.valid,
            "Misaligned store does not retire"
        );

        check(
            model.dmem[2] == 0 &&
            model.dmem[3] == 0 &&
            model.dmem[4] == 0 &&
            model.dmem[5] == 0,
            "Misaligned store no memory update"
        );

        // ======================================
        // TEST 7: MISALIGNED JUMP
        // ======================================

        model.reset();

        // JAL x1,+2

        model.imem[0] = 32'h002000EF;

        txn = model.step();

        check(
            model.faulted,
            "Misaligned jump fault"
        );

        check(
            !txn.valid,
            "Misaligned jump does not retire"
        );

        check(
            model.regs[1] == 0,
            "Faulting jump no link register update"
        );

        // ======================================
        // TEST 8: FULL RV32I WORKLOAD
        // ======================================

        model.reset();

        model.load_program(
            "../programs/hex/rv32i_full_test.hex"
        );

        completed = 0;

        steps = 0;

        for (int i = 0; i < 5000; i++) begin

            txn = model.step();

            if (model.faulted)

                $fatal(
                    1,
                    "Reference fault PC=%08h: %s",
                    model.pc,
                    model.fault_reason
                );

            if (!txn.valid)

                $fatal(
                    1,
                    "Invalid reference retirement"
                );

            steps++;

            if (txn.reg_write &&
                txn.rd == 31) begin

                if (txn.rd_data == 32'hFFFFFFFF)

                    $fatal(
                        1,
                        "Reference program failed PC=%08h",
                        txn.pc
                    );

                if (txn.rd_data == 1) begin

                    completed = 1;

                    break;

                end

            end

        end

        check(
            completed,
            "Full RV32I workload completed"
        );

        check(
            model.regs[31] == 1,
            "Final success signature"
        );

        check(
            steps == 253,
            "Expected 253 retired instructions"
        );

        check(
            model.retired_count == 253,
            "Reference retirement count"
        );

        check(
            txn.pc == 32'h00000400,
            "Expected completion PC"
        );

        check(
            model.regs[17] == 25,
            "Repeated ADDI result"
        );

        check(
            model.regs[18] == 50,
            "Repeated ADD result"
        );

        check(
            model.regs[19] == 100,
            "Wakeup sequence result"
        );

        check(
            model.regs[4] == 70,
            "Forwarding workload result"
        );

        check(
            model.regs[7] == 71,
            "Load-use workload result"
        );

        check(
            model.regs[6] == 0,
            "Wrong-path store suppression"
        );

        check(
            model.regs[25] == 11,
            "Wrong-path register write suppression"
        );

        check(
            model.regs[0] == 0,
            "Final x0 state"
        );

        check(
            model.read_memory(272,4) == 70,
            "Final stored word"
        );

        check(
            model.read_memory(276,4) == 0,
            "Wrong-path memory remains unchanged"
        );

        check(
            model.read_memory(256,4) ==
            32'h12345578,
            "Final byte-lane memory contents"
        );

        // ======================================
        // FINAL REPORT
        // ======================================

        $display("====================================");
        $display(" REFERENCE MODEL SUMMARY");
        $display("====================================");

        $display(
            "Retired instructions : %0d",
            model.retired_count
        );

        $display(
            "Completion PC        : %08h",
            txn.pc
        );

        $display(
            "Total checks         : %0d",
            passed + failed
        );

        $display(
            "Passed               : %0d",
            passed
        );

        $display(
            "Failed               : %0d",
            failed
        );

        if (failed == 0) begin

            $display(
                "RV32I REFERENCE MODEL TEST PASSED"
            );

            $finish;

        end

        else begin

            $fatal(
                1,
                "RV32I REFERENCE MODEL TEST FAILED"
            );

        end

    end

endmodule

