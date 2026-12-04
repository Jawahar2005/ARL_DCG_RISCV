
`timescale 1ns/1ps

module register_file_tb;

    logic clk;
    logic rst_n;
    logic write_en;

    logic [4:0] rs1_addr;
    logic [4:0] rs2_addr;
    logic [4:0] rd_addr;

    logic [31:0] write_data;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;

    int pass_count = 0;
    int fail_count = 0;

    // DUT instantiation
    register_file dut (

        .clk        (clk),
        .rst_n      (rst_n),
        .write_en   (write_en),
        .rs1_addr   (rs1_addr),
        .rs2_addr   (rs2_addr),
        .rd_addr    (rd_addr),
        .write_data (write_data),
        .rs1_data   (rs1_data),
        .rs2_data   (rs2_data)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Reset task
    task automatic reset_dut();

        @(negedge clk);

        rst_n    = 0;
        write_en = 0;

        repeat (2) @(negedge clk);

        rst_n = 1;

    endtask

    // Register write task
    task automatic write_reg(

        input logic [4:0]  addr,
        input logic [31:0] data,
        input logic        en

    );

        @(negedge clk);

        rd_addr    = addr;
        write_data = data;
        write_en   = en;

        @(posedge clk);
        #1;

        @(negedge clk);

        write_en = 0;

    endtask

    // Self-checking read task
    task automatic check_read(

        input logic [4:0]  addr1,
        input logic [4:0]  addr2,
        input logic [31:0] expected1,
        input logic [31:0] expected2,
        input string       test_name

    );

        rs1_addr = addr1;
        rs2_addr = addr2;

        #1;

        if ((rs1_data === expected1) &&
            (rs2_data === expected2)) begin

            pass_count++;

            $display(
                "PASS: %s RS1=%h RS2=%h",
                test_name, rs1_data, rs2_data
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%h,%h Actual=%h,%h",
                test_name,
                expected1, expected2,
                rs1_data, rs2_data
            );

        end

    endtask

    initial begin

        rst_n      = 1;
        write_en   = 0;
        rs1_addr   = 0;
        rs2_addr   = 0;
        rd_addr    = 0;
        write_data = 0;

        // Test 1: Reset
        reset_dut();

        check_read(1, 31, 0, 0,
                   "RESET_CHECK");

        // Test 2: Basic write and read
        write_reg(5, 100, 1);

        check_read(5, 0, 100, 0,
                   "BASIC_WRITE_READ");

        // Test 3: Two independent read ports
        write_reg(10, 200, 1);

        check_read(5, 10, 100, 200,
                   "DUAL_READ");

        // Test 4: Write protection of x0
        write_reg(0, 32'hFFFFFFFF, 1);

        check_read(0, 0, 0, 0,
                   "X0_PROTECTION");

        // Test 5: Write enable disabled
        write_reg(5, 999, 0);

        check_read(5, 10, 100, 200,
                   "WRITE_DISABLED");

        // Test 6: Overwrite register
        write_reg(5, 500, 1);

        check_read(5, 10, 500, 200,
                   "OVERWRITE");

        // Test 7: Maximum data value
        write_reg(31, 32'hFFFFFFFF, 1);

        check_read(31, 0, 32'hFFFFFFFF, 0,
                   "MAX_DATA");

        // Test 8: Same register on both ports
        check_read(31, 31,
                   32'hFFFFFFFF,
                   32'hFFFFFFFF,
                   "SAME_REGISTER_READ");

        // Test 9: MSB set
        write_reg(15, 32'h80000000, 1);

        check_read(15, 0, 32'h80000000, 0,
                   "MSB_DATA");

        // Test 10: Redundant write
        write_reg(15, 32'h80000000, 1);

        check_read(15, 0, 32'h80000000, 0,
                   "REDUNDANT_WRITE");

        // Write all general-purpose registers
        for (int i = 1; i < 32; i++) begin

            write_reg(5'(i), 32'(i * 100), 1);

        end

        // Verify all 31 writable registers
        for (int i = 1; i < 32; i++) begin

            check_read(
                5'(i),
                5'd0,
                32'(i * 100),
                32'd0,
                $sformatf("REGISTER_X%0d", i)
            );

        end

        // Reset after register writes
        reset_dut();

        // Verify all registers after reset
        for (int i = 0; i < 32; i++) begin

            check_read(
                5'(i),
                5'd0,
                32'd0,
                32'd0,
                $sformatf("RESET_X%0d", i)
            );

        end

        $display("================================");
        $display(" REGISTER FILE VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Register file verification failed");

        $finish;

    end

endmodule

