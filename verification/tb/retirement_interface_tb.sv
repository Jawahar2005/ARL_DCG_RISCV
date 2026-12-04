
`timescale 1ns/1ps

module retirement_interface_tb;

    logic clk = 0;
    logic rst_n;

    always #5 clk = ~clk;

    logic ex_valid;
    logic ex_commit;
    logic ex_fault;

    logic [31:0] ex_pc;
    logic [31:0] ex_instruction;

    logic ex_redirect_valid;
    logic [31:0] ex_redirect_pc;

    logic ex_reg_write;
    logic [4:0] ex_rd_addr;
    logic [31:0] ex_wb_data;

    logic ex_mem_read;
    logic ex_mem_write;
    logic [1:0] ex_mem_size;

    logic [31:0] ex_mem_addr;
    logic [31:0] ex_mem_rdata;
    logic [31:0] ex_mem_wdata;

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
    logic [31:0] retire_mem_rdata;
    logic [31:0] retire_mem_wdata;

    logic [3:0] retire_mem_rmask;
    logic [3:0] retire_mem_wmask;

    logic [63:0] instruction_count;

    int pass_count = 0;
    int fail_count = 0;

    retirement_interface dut (.*);

    // =====================================
    // CHECK TASK
    // =====================================

    task automatic check(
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
    // DEFAULT INPUTS
    // =====================================

    task automatic defaults();

        ex_valid  = 1'b0;
        ex_commit = 1'b0;
        ex_fault  = 1'b0;

        ex_pc          = 32'h00000100;
        ex_instruction = 32'h00500093;

        ex_redirect_valid = 1'b0;
        ex_redirect_pc    = 32'h00000200;

        ex_reg_write = 1'b0;
        ex_rd_addr   = 5'd0;
        ex_wb_data   = 32'd0;

        ex_mem_read  = 1'b0;
        ex_mem_write = 1'b0;
        ex_mem_size  = 2'd2;

        ex_mem_addr  = 32'h00001000;
        ex_mem_rdata = 32'd0;
        ex_mem_wdata = 32'd0;

    endtask

    // =====================================
    // PREPARE VALID INSTRUCTION
    // =====================================

    task automatic prepare();

        @(negedge clk);

        defaults();

        ex_valid  = 1'b1;
        ex_commit = 1'b1;

    endtask

    // =====================================
    // MEMORY TEST TASK
    // =====================================

    task automatic memory_test(

        input bit is_store,
        input logic [1:0] size,
        input logic [1:0] offset,
        input logic [3:0] expected_mask,
        input logic [31:0] expected_data,
        input string name

    );

        prepare();

        ex_mem_read  = !is_store;
        ex_mem_write = is_store;

        ex_mem_size = size;

        ex_mem_addr =
            32'h00001000 + {30'd0, offset};

        ex_mem_rdata = 32'h89ABCDEF;
        ex_mem_wdata = 32'h89ABCDEF;

        #1;

        if (is_store) begin

            check(

                retire_valid &&
                retire_mem_write &&
                !retire_mem_read &&

                retire_mem_addr ==
                    32'h00001000 &&

                retire_mem_wmask ==
                    expected_mask &&

                retire_mem_wdata ==
                    expected_data &&

                retire_mem_rmask == 0 &&
                retire_mem_rdata == 0,

                name

            );

        end
        else begin

            check(

                retire_valid &&
                retire_mem_read &&
                !retire_mem_write &&

                retire_mem_addr ==
                    32'h00001000 &&

                retire_mem_rmask ==
                    expected_mask &&

                retire_mem_rdata ==
                    expected_data &&

                retire_mem_wmask == 0 &&
                retire_mem_wdata == 0,

                name

            );

        end

        @(posedge clk);
        #1;

    endtask

    // =====================================
    // MAIN TEST SEQUENCE
    // =====================================

    initial begin

        defaults();

        rst_n = 0;

        #2;

        // T01: Reset

        check(

            !retire_valid &&
            instruction_count == 0,

            "T01_RESET"

        );

        @(negedge clk);

        rst_n = 1;

        // T02: First instruction

        prepare();

        ex_reg_write = 1;
        ex_rd_addr   = 5'd1;
        ex_wb_data   = 32'd5;

        #1;

        check(

            retire_valid &&
            retire_order == 0 &&
            retire_pc == 32'h100 &&
            retire_instr == 32'h00500093 &&
            retire_next_pc == 32'h104 &&
            retire_reg_write &&
            retire_rd == 5'd1 &&
            retire_rd_data == 32'd5,

            "T02_FIRST_INSTRUCTION"

        );

        @(posedge clk);
        #1;

        // T03: Counter increment

        check(

            instruction_count == 1,

            "T03_COUNTER_INCREMENT"

        );

        // T04: Invalid instruction

        prepare();

        ex_valid = 0;

        #1;

        check(

            !retire_valid &&
            !retire_reg_write &&
            !retire_mem_read &&
            !retire_mem_write,

            "T04_INVALID"

        );

        @(posedge clk);
        #1;

        // T05: Invalid instruction not counted

        check(

            instruction_count == 1,

            "T05_INVALID_NOT_COUNTED"

        );

        // T06: Stall / no commit

        prepare();

        ex_commit = 0;

        #1;

        check(

            !retire_valid,

            "T06_NO_COMMIT"

        );

        repeat (3) begin

            @(posedge clk);
            #1;

        end

        // T07: No duplicate retirement

        check(

            instruction_count == 1,

            "T07_STALL_COUNTER_HOLD"

        );

        // T08: Fault suppression

        prepare();

        ex_fault = 1;

        ex_reg_write = 1;
        ex_rd_addr = 5'd3;

        ex_mem_write = 1;

        #1;

        check(

            !retire_valid &&
            !retire_reg_write &&
            !retire_mem_write &&
            retire_mem_wmask == 0,

            "T08_FAULT_SUPPRESSION"

        );

        @(posedge clk);
        #1;

        // T09: Fault not counted

        check(

            instruction_count == 1,

            "T09_FAULT_NOT_COUNTED"

        );

        // T10: NOP retires

        prepare();

        ex_instruction = 32'h00000013;
        ex_reg_write   = 1;
        ex_rd_addr     = 0;

        #1;

        check(

            retire_valid &&
            !retire_reg_write &&
            retire_rd == 0 &&
            retire_rd_data == 0,

            "T10_NOP_X0"

        );

        @(posedge clk);
        #1;

        // T11: NOP counted

        check(

            instruction_count == 2,

            "T11_NOP_COUNTED"

        );

        // T12: Taken branch

        prepare();

        ex_redirect_valid = 1;
        ex_redirect_pc = 32'h00000200;

        #1;

        check(

            retire_valid &&
            retire_next_pc == 32'h200 &&
            !retire_reg_write,

            "T12_TAKEN_BRANCH"

        );

        @(posedge clk);
        #1;

        // T13: Untaken branch

        prepare();

        #1;

        check(

            retire_next_pc == 32'h104,

            "T13_NOT_TAKEN_BRANCH"

        );

        @(posedge clk);
        #1;

        // T14: JAL writeback

        prepare();

        ex_redirect_valid = 1;
        ex_redirect_pc = 32'h300;

        ex_reg_write = 1;
        ex_rd_addr = 5'd1;
        ex_wb_data = 32'h104;

        #1;

        check(

            retire_next_pc == 32'h300 &&
            retire_reg_write &&
            retire_rd == 5'd1 &&
            retire_rd_data == 32'h104,

            "T14_JAL_WRITEBACK"

        );

        @(posedge clk);
        #1;

        // T15-T21: Store byte lanes

        memory_test(
            1, 0, 0, 4'b0001,
            32'h000000EF, "T15_SB_LANE0"
        );

        memory_test(
            1, 0, 1, 4'b0010,
            32'h0000EF00, "T16_SB_LANE1"
        );

        memory_test(
            1, 0, 2, 4'b0100,
            32'h00EF0000, "T17_SB_LANE2"
        );

        memory_test(
            1, 0, 3, 4'b1000,
            32'hEF000000, "T18_SB_LANE3"
        );

        memory_test(
            1, 1, 0, 4'b0011,
            32'h0000CDEF, "T19_SH_LOW"
        );

        memory_test(
            1, 1, 2, 4'b1100,
            32'hCDEF0000, "T20_SH_HIGH"
        );

        memory_test(
            1, 2, 0, 4'b1111,
            32'h89ABCDEF, "T21_SW"
        );

        // T22-T28: Load byte lanes

        memory_test(
            0, 0, 0, 4'b0001,
            32'h000000EF, "T22_LB_LANE0"
        );

        memory_test(
            0, 0, 1, 4'b0010,
            32'h0000EF00, "T23_LB_LANE1"
        );

        memory_test(
            0, 0, 2, 4'b0100,
            32'h00EF0000, "T24_LB_LANE2"
        );

        memory_test(
            0, 0, 3, 4'b1000,
            32'hEF000000, "T25_LB_LANE3"
        );

        memory_test(
            0, 1, 0, 4'b0011,
            32'h0000CDEF, "T26_LH_LOW"
        );

        memory_test(
            0, 1, 2, 4'b1100,
            32'hCDEF0000, "T27_LH_HIGH"
        );

        memory_test(
            0, 2, 0, 4'b1111,
            32'h89ABCDEF, "T28_LW"
        );

        // T29: Signed load writeback

        prepare();

        ex_mem_read = 1;
        ex_mem_size = 0;
        ex_mem_addr = 32'h1002;

        ex_mem_rdata = 32'hFFFFFF80;

        ex_reg_write = 1;
        ex_rd_addr = 5'd5;
        ex_wb_data = 32'hFFFFFF80;

        #1;

        check(

            retire_rd_data == 32'hFFFFFF80 &&
            retire_mem_rdata == 32'h00800000 &&
            retire_mem_rmask == 4'b0100,

            "T29_SIGNED_LOAD"

        );

        @(posedge clk);
        #1;

        // T30: Unsigned load writeback

        prepare();

        ex_mem_read = 1;
        ex_mem_size = 0;

        ex_mem_rdata = 32'h00000080;

        ex_reg_write = 1;
        ex_rd_addr = 5'd5;
        ex_wb_data = 32'h00000080;

        #1;

        check(

            retire_rd_data == 32'h00000080 &&
            retire_mem_rdata == 32'h00000080,

            "T30_UNSIGNED_LOAD"

        );

        @(posedge clk);
        #1;

        // T31: Load targeting x0

        prepare();

        ex_mem_read = 1;

        ex_reg_write = 1;
        ex_rd_addr = 0;

        #1;

        check(

            retire_valid &&
            retire_mem_read &&
            !retire_reg_write,

            "T31_LOAD_TO_X0"

        );

        @(posedge clk);
        #1;

        // T32: Final instruction count

        check(

            instruction_count == 22,

            "T32_INSTRUCTION_COUNT"

        );

        // T33: Inactive record

        @(negedge clk);

        defaults();

        #1;

        check(

            !retire_valid &&
            retire_pc == 0 &&
            retire_instr == 0 &&
            retire_next_pc == 0 &&
            retire_rd_data == 0 &&
            retire_mem_addr == 0 &&
            retire_mem_rmask == 0 &&
            retire_mem_wmask == 0,

            "T33_INACTIVE_RECORD"

        );

        // T34: Asynchronous reset

        rst_n = 0;

        #1;

        check(

            instruction_count == 0 &&
            !retire_valid,

            "T34_ASYNC_RESET"

        );

        // T35: Reset recovery

        @(negedge clk);

        rst_n = 1;

        ex_valid = 1;
        ex_commit = 1;

        #1;

        check(

            retire_valid &&
            retire_order == 0,

            "T35_RESET_RECOVERY"

        );

        @(posedge clk);
        #1;

        // =================================
        // FINAL SUMMARY
        // =================================

        $display("==============================");
        $display(" RETIREMENT INTERFACE SUMMARY");
        $display("==============================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("==============================");

        if (fail_count != 0)

            $fatal(1, "RETIREMENT INTERFACE FAILED");

        $display("RETIREMENT INTERFACE PASSED");

        $finish;

    end

    initial begin

        #10000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

