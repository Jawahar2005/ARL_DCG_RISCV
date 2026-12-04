
`timescale 1ns/1ps

module riscv_core_baseline_tb;

    logic clk = 0;
    logic rst_n = 0;
    logic halt_req = 0;

    logic halted;
    logic fault_halted;

    logic [31:0] current_pc;

    logic retire_valid;
    logic [63:0] retire_order;

    logic [31:0] retire_pc;
    logic [31:0] retire_instr;
    logic [31:0] retire_next_pc;

    logic retire_reg_write;
    logic [4:0] retire_rd;
    logic [31:0] retire_rd_data;

    logic retire_mem_read;
    logic retire_mem_write;

    logic [31:0] retire_mem_addr;
    logic [31:0] retire_mem_wdata;
    logic [31:0] retire_mem_rdata;

    logic [3:0] retire_mem_rmask;
    logic [3:0] retire_mem_wmask;

    logic [63:0] cycle_count;
    logic [63:0] instruction_count;
    logic [63:0] stall_count;
    logic [63:0] redirect_count;

    logic [31:0] shadow_regs [0:31];

    int pass_count = 0;
    int fail_count = 0;
    int retired = 0;

    bit test_done = 0;

    // 100 MHz clock
    always #5 clk = ~clk;

    riscv_core_baseline #(

        .RESET_PC(32'h00000000),
        .IMEM_DEPTH(1024),
        .DMEM_BYTES(4096),

        .INIT_FILE(
            "../programs/hex/baseline_test.hex"
        )

    ) dut (.*);

    // =====================================
    // Expected retirement sequence
    // =====================================

    logic [31:0] expected_pc [0:17] = '{

        32'h00, 32'h04, 32'h08,
        32'h0C, 32'h10, 32'h14,
        32'h18, 32'h1C, 32'h20,
        32'h24, 32'h28, 32'h30,
        32'h34, 32'h3C, 32'h40,
        32'h44, 32'h48, 32'h4C

    };

    logic [4:0] expected_rd [0:17] = '{

        5'd1, 5'd2, 5'd3,
        5'd4, 5'd5, 5'd6,
        5'd7, 5'd0, 5'd8,
        5'd9, 5'd0, 5'd10,
        5'd11, 5'd12, 5'd13,
        5'd14, 5'd0, 5'd31

    };

    logic [31:0] expected_data [0:17] = '{

        32'd5, 32'd10, 32'd15,
        32'd5, 32'd0, 32'd15,
        32'd15, 32'd0, 32'd15,
        32'd20, 32'd0, 32'd42,
        32'd56, 32'd7, 32'h12345000,
        32'd68, 32'd0, 32'd1

    };

    // =====================================
    // Self-checking task
    // =====================================

    task automatic check (

        input logic condition,
        input string name

    );

        if (condition === 1'b1) begin

            pass_count++;
            $display("PASS: %s", name);

        end
        else begin

            fail_count++;
            $error("FAIL: %s", name);

        end

    endtask

    // =====================================
    // Retirement monitor
    // =====================================

    always @(posedge clk) begin

        if (rst_n && !test_done) begin

            if (fault_halted)
                $fatal(1, "Unexpected processor fault");

            if (retire_valid) begin

                if (retired >= 18)
                    $fatal(1, "Unexpected retirement");

                $display(

                    "RETIRE %0d PC=%08h INSTR=%08h RD=%0d DATA=%08h",

                    retire_order,
                    retire_pc,
                    retire_instr,
                    retire_rd,
                    retire_rd_data

                );

                check(
                    retire_order === retired,
                    "RETIRE_ORDER"
                );

                check(
                    retire_pc === expected_pc[retired],
                    "RETIRE_PC"
                );

                check(
                    retire_reg_write ===
                    (expected_rd[retired] != 0),
                    "REGISTER_WRITE_ENABLE"
                );

                check(
                    retire_rd === expected_rd[retired],
                    "DESTINATION_REGISTER"
                );

                check(
                    retire_rd_data ===
                    expected_data[retired],
                    "WRITEBACK_DATA"
                );

                if (retire_reg_write)
                    shadow_regs[retire_rd] =
                        retire_rd_data;

                // Store verification
                if (retire_pc == 32'h1C) begin

                    check(
                        retire_mem_write &&
                        !retire_mem_read,
                        "STORE_OPERATION"
                    );

                    check(
                        retire_mem_addr == 0,
                        "STORE_ADDRESS"
                    );

                    check(
                        retire_mem_wdata == 15,
                        "STORE_DATA"
                    );

                    check(
                        retire_mem_wmask == 4'b1111,
                        "STORE_BYTE_MASK"
                    );

                end
                else begin

                    check(
                        !retire_mem_write,
                        "NO_UNEXPECTED_STORE"
                    );

                end

                // Load verification
                if (retire_pc == 32'h20) begin

                    check(
                        retire_mem_read &&
                        !retire_mem_write,
                        "LOAD_OPERATION"
                    );

                    check(
                        retire_mem_addr == 0,
                        "LOAD_ADDRESS"
                    );

                    check(
                        retire_mem_rdata == 15,
                        "LOAD_DATA"
                    );

                    check(
                        retire_mem_rmask == 4'b1111,
                        "LOAD_BYTE_MASK"
                    );

                end
                else begin

                    check(
                        !retire_mem_read,
                        "NO_UNEXPECTED_LOAD"
                    );

                end

                // Next PC verification
                case (retire_pc)

                    32'h28:

                        check(
                            retire_next_pc == 32'h30,
                            "BRANCH_TARGET"
                        );

                    32'h34:

                        check(
                            retire_next_pc == 32'h3C,
                            "JUMP_TARGET"
                        );

                    default:

                        check(
                            retire_next_pc ==
                            retire_pc + 32'd4,
                            "SEQUENTIAL_NEXT_PC"
                        );

                endcase

                retired++;

                if (retired == 18)
                    test_done = 1;

            end

        end

    end

    // =====================================
    // Test sequence
    // =====================================

    initial begin

        for (int i = 0; i < 32; i++)
            shadow_regs[i] = 32'd0;

        rst_n = 0;

        repeat (3) @(negedge clk);

        rst_n = 1;

        wait (test_done);

        // Allow final architectural write
        // and counter updates to settle.
        @(negedge clk);

        halt_req = 1;

        #1;

        // Final architectural checks

        check(dut.u_rf.regs[0] == 0, "X0_IMMUTABLE");

        check(dut.u_rf.regs[1] == 5, "X1_FINAL");
        check(dut.u_rf.regs[2] == 10, "X2_FINAL");
        check(dut.u_rf.regs[3] == 15, "X3_FINAL");
        check(dut.u_rf.regs[4] == 5, "X4_FINAL");

        check(dut.u_rf.regs[5] == 0, "X5_FINAL");
        check(dut.u_rf.regs[6] == 15, "X6_FINAL");
        check(dut.u_rf.regs[7] == 15, "X7_FINAL");

        check(dut.u_rf.regs[8] == 15, "X8_LOAD");
        check(dut.u_rf.regs[9] == 20, "X9_FORWARD");

        check(dut.u_rf.regs[10] == 42, "X10_BRANCH");
        check(dut.u_rf.regs[11] == 56, "X11_LINK");
        check(dut.u_rf.regs[12] == 7, "X12_JUMP");

        check(
            dut.u_rf.regs[13] == 32'h12345000,
            "X13_LUI"
        );

        check(dut.u_rf.regs[14] == 68, "X14_AUIPC");

        check(dut.u_rf.regs[31] == 1, "TEST_SIGNATURE");

        check(

            {
                dut.u_dmem.mem[3],
                dut.u_dmem.mem[2],
                dut.u_dmem.mem[1],
                dut.u_dmem.mem[0]
            } == 32'd15,

            "FINAL_MEMORY_CONTENT"

        );

        // Compare retirement model against
        // actual physical register file.

        for (int i = 0; i < 32; i++) begin

            check(

                dut.u_rf.regs[i] === shadow_regs[i],

                $sformatf("SHADOW_REGISTER_X%0d", i)

            );

        end

        check(instruction_count == 18, "RETIRE_COUNT");

        check(redirect_count == 2, "REDIRECT_COUNT");

        check(!fault_halted, "NO_FAULT");

        check(halted, "HALT_REQUEST");

        $display("================================");
        $display(" BASELINE PROCESSOR VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("Cycles      : %0d", cycle_count);

        $display("Instructions: %0d",
                 instruction_count);

        $display("Stalls      : %0d", stall_count);

        $display("Redirects   : %0d", redirect_count);

        if (instruction_count != 0)
            $display(
                "CPI         : %0.4f",
                real'(cycle_count) /
                real'(instruction_count)
            );

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Baseline verification failed");

        $finish;

    end

    // Simulation timeout
    initial begin

        #10000;

        $fatal(
            1,
            "TIMEOUT: Processor did not complete"
        );

    end

endmodule

