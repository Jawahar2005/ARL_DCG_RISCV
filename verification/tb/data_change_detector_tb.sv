
`timescale 1ns/1ps

module data_change_detector_tb;

    logic [31:0] id_rs1_data;
    logic [31:0] id_rs2_data;
    logic [31:0] id_imm;
    logic [31:0] id_pc;
    logic [4:0]  id_rd_addr;

    logic [31:0] ex_rs1_data;
    logic [31:0] ex_rs2_data;
    logic [31:0] ex_imm;
    logic [31:0] ex_pc;
    logic [4:0]  ex_rd_addr;

    logic rs1_changed;
    logic rs2_changed;
    logic imm_changed;
    logic pc_changed;
    logic rd_changed;
    logic store_data_changed;

    logic [8:0] data_change_mask;

    int pass_count = 0;
    int fail_count = 0;

    data_change_detector dut (.*);

    // =====================================
    // DEFAULT INPUT VALUES
    // =====================================

    task automatic defaults();

        ex_rs1_data = 32'h00000005;
        ex_rs2_data = 32'h0000000A;
        ex_imm      = 32'h00000004;
        ex_pc       = 32'h00000020;
        ex_rd_addr  = 5'd5;

        id_rs1_data = ex_rs1_data;
        id_rs2_data = ex_rs2_data;
        id_imm      = ex_imm;
        id_pc       = ex_pc;
        id_rd_addr  = ex_rd_addr;

    endtask

    // =====================================
    // SELF-CHECKING TASK
    // =====================================

    task automatic check (

        input logic [4:0] expected,
        input string test_name

    );

        logic [8:0] expected_mask;

        expected_mask = {

            expected[4],  // RS1
            expected[3],  // RS2
            expected[2],  // IMM
            expected[1],  // PC
            expected[0],  // RD

            3'b111,

            expected[3]   // Store data

        };

        #10;

        if (

            ({rs1_changed,
              rs2_changed,
              imm_changed,
              pc_changed,
              rd_changed} === expected) &&

            (store_data_changed === expected[3]) &&

            (data_change_mask === expected_mask)

        ) begin

            pass_count++;

            $display(
                "PASS: %-30s Mask=%09b",
                test_name,
                data_change_mask
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%09b Actual=%09b",
                test_name,
                expected_mask,
                data_change_mask
            );

        end

    endtask

    // =====================================
    // DIRECTED VERIFICATION
    // =====================================

    initial begin

        $display("==============================");
        $display(" DATA CHANGE DETECTOR TEST");
        $display("==============================");

        // T01: All values identical

        defaults();

        check(5'b00000, "T01_ALL_EQUAL");

        // T02: RS1 changes

        defaults();
        id_rs1_data = 32'd20;

        check(5'b10000, "T02_RS1_CHANGE");

        // T03: RS2 changes

        defaults();
        id_rs2_data = 32'd30;

        check(5'b01000, "T03_RS2_CHANGE");

        // T04: Immediate changes

        defaults();
        id_imm = 32'd100;

        check(5'b00100, "T04_IMM_CHANGE");

        // T05: PC changes

        defaults();
        id_pc = 32'h00000024;

        check(5'b00010, "T05_PC_CHANGE");

        // T06: RD changes

        defaults();
        id_rd_addr = 5'd7;

        check(5'b00001, "T06_RD_CHANGE");

        // T07: All values change

        defaults();

        id_rs1_data = ~ex_rs1_data;
        id_rs2_data = ~ex_rs2_data;
        id_imm      = ~ex_imm;
        id_pc       = ~ex_pc;
        id_rd_addr  = ~ex_rd_addr;

        check(5'b11111, "T07_ALL_CHANGED");

        // T08: Both source operands change

        defaults();

        id_rs1_data = 32'd100;
        id_rs2_data = 32'd200;

        check(5'b11000, "T08_BOTH_OPERANDS");

        // T09: Immediate and PC change

        defaults();

        id_imm = 32'd8;
        id_pc  = 32'd64;

        check(5'b00110, "T09_IMM_AND_PC");

        // T10: RD changes to x0

        defaults();
        id_rd_addr = 5'd0;

        check(5'b00001, "T10_RD_TO_X0");

        // T11: RD changes from x0

        defaults();

        ex_rd_addr = 5'd0;
        id_rd_addr = 5'd31;

        check(5'b00001, "T11_RD_FROM_X0");

        // T12: Identical negative values

        defaults();

        id_rs1_data = 32'hFFFFFFFF;
        ex_rs1_data = 32'hFFFFFFFF;

        check(5'b00000, "T12_NEGATIVE_EQUAL");

        // T13: Sign-bit change

        defaults();

        ex_rs1_data = 32'h00000000;
        id_rs1_data = 32'h80000000;

        check(5'b10000, "T13_SIGN_BIT_CHANGE");

        // T14: All-zero payloads

        defaults();

        id_rs1_data = 0;
        id_rs2_data = 0;
        id_imm      = 0;
        id_pc       = 0;
        id_rd_addr  = 0;

        ex_rs1_data = 0;
        ex_rs2_data = 0;
        ex_imm      = 0;
        ex_pc       = 0;
        ex_rd_addr  = 0;

        check(5'b00000, "T14_ALL_ZERO");

        // T15: All-one payloads

        defaults();

        id_rs1_data = '1;
        id_rs2_data = '1;
        id_imm      = '1;
        id_pc       = '1;
        id_rd_addr  = '1;

        ex_rs1_data = '1;
        ex_rs2_data = '1;
        ex_imm      = '1;
        ex_pc       = '1;
        ex_rd_addr  = '1;

        check(5'b00000, "T15_ALL_ONE");

        // T16: Recovery after data change

        defaults();
        id_rs1_data = 32'd99;

        check(5'b10000, "T16_BEFORE_RECOVERY");

        // T17: Stored value catches up

        ex_rs1_data = id_rs1_data;

        check(5'b00000, "T17_AFTER_RECOVERY");

        // T18: Store data follows RS2

        defaults();
        id_rs2_data = 32'h12345678;

        check(5'b01000, "T18_STORE_DATA_CHANGE");

        // =====================================
        // EXHAUSTIVE CHANGE COMBINATIONS
        // 2^5 = 32 combinations
        // =====================================

        for (int i = 0; i < 32; i++) begin

            defaults();

            if (i[4])
                id_rs1_data = ~ex_rs1_data;

            if (i[3])
                id_rs2_data = ~ex_rs2_data;

            if (i[2])
                id_imm = ~ex_imm;

            if (i[1])
                id_pc = ~ex_pc;

            if (i[0])
                id_rd_addr = ~ex_rd_addr;

            check(

                i[4:0],

                $sformatf(
                    "CHANGE_COMBO_%0d", i
                )

            );

        end

        // =====================================
        // SINGLE-BIT CHANGE VERIFICATION
        // =====================================

        // RS1: 32 bits

        for (int i = 0; i < 32; i++) begin

            defaults();

            id_rs1_data =
                ex_rs1_data ^ (32'h1 << i);

            check(
                5'b10000,
                $sformatf("RS1_BIT_%0d", i)
            );

        end

        // RS2: 32 bits

        for (int i = 0; i < 32; i++) begin

            defaults();

            id_rs2_data =
                ex_rs2_data ^ (32'h1 << i);

            check(
                5'b01000,
                $sformatf("RS2_BIT_%0d", i)
            );

        end

        // Immediate: 32 bits

        for (int i = 0; i < 32; i++) begin

            defaults();

            id_imm =
                ex_imm ^ (32'h1 << i);

            check(
                5'b00100,
                $sformatf("IMM_BIT_%0d", i)
            );

        end

        // PC: 32 bits

        for (int i = 0; i < 32; i++) begin

            defaults();

            id_pc =
                ex_pc ^ (32'h1 << i);

            check(
                5'b00010,
                $sformatf("PC_BIT_%0d", i)
            );

        end

        // RD: 5 bits

        for (int i = 0; i < 5; i++) begin

            defaults();

            id_rd_addr =
                ex_rd_addr ^ (5'b1 << i);

            check(
                5'b00001,
                $sformatf("RD_BIT_%0d", i)
            );

        end

        // =====================================
        // RANDOMIZED DATA VERIFICATION
        // =====================================

        for (int i = 0; i < 100; i++) begin

            logic [4:0] expected_random;

            ex_rs1_data = $urandom;
            ex_rs2_data = $urandom;
            ex_imm      = $urandom;
            ex_pc       = $urandom;
            ex_rd_addr  = $urandom_range(31,0);

            id_rs1_data = $urandom_range(1,0)
                          ? ex_rs1_data : $urandom;

            id_rs2_data = $urandom_range(1,0)
                          ? ex_rs2_data : $urandom;

            id_imm = $urandom_range(1,0)
                     ? ex_imm : $urandom;

            id_pc = $urandom_range(1,0)
                    ? ex_pc : $urandom;

            id_rd_addr = $urandom_range(1,0)
                         ? ex_rd_addr
                         : $urandom_range(31,0);

            expected_random = {

                (id_rs1_data != ex_rs1_data),
                (id_rs2_data != ex_rs2_data),
                (id_imm      != ex_imm),
                (id_pc       != ex_pc),
                (id_rd_addr  != ex_rd_addr)

            };

            check(

                expected_random,

                $sformatf(
                    "RANDOM_TEST_%0d", i
                )

            );

        end

        // =====================================
        // VERIFICATION SUMMARY
        // =====================================

        $display("==============================");
        $display(" DATA CHANGE DETECTOR SUMMARY");
        $display("==============================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("==============================");

        if (fail_count != 0)

            $fatal(
                1,
                "DATA CHANGE DETECTOR FAILED"
            );

        $display("DATA CHANGE DETECTOR PASSED");

        $finish;

    end

    initial begin

        #10000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

