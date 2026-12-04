
`timescale 1ns/1ps

module data_memory_tb;

    logic clk;
    logic rst_n;

    logic mem_read;
    logic mem_write;

    logic [31:0] addr;
    logic [31:0] write_data;

    logic [1:0] mem_size;
    logic       load_unsigned;

    logic [31:0] read_data;
    logic        addr_error;

    int pass_count = 0;
    int fail_count = 0;

    localparam BYTE = 2'd0,
               HALF = 2'd1,
               WORD = 2'd2;

    // DUT instantiation
    data_memory #(

        .MEM_BYTES (4096),
        .BASE_ADDR (32'h00000000)

    ) dut (

        .clk           (clk),
        .rst_n         (rst_n),

        .mem_read      (mem_read),
        .mem_write     (mem_write),

        .addr          (addr),
        .write_data    (write_data),
	.write_commit (1'b1),

        .mem_size      (mem_size),
        .load_unsigned (load_unsigned),

        .read_data     (read_data),
        .addr_error    (addr_error)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Common result checker
    task automatic check_result(

        input logic        condition,
        input string       test_name

    );

        if (condition === 1'b1) begin

            pass_count++;

            $display(
                "PASS: %s Addr=%h Data=%h Error=%b",
                test_name, addr, read_data, addr_error
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Addr=%h Data=%h Error=%b",
                test_name, addr, read_data, addr_error
            );

        end

    endtask

    // Reset task
    task automatic reset_dut();

        @(negedge clk);

        rst_n     = 0;
        mem_read  = 0;
        mem_write = 0;

        repeat (2) @(negedge clk);

        rst_n = 1;

    endtask

    // Store task
    task automatic store(

        input logic [31:0] test_addr,
        input logic [31:0] data,
        input logic [1:0]  size,
        input logic        expected_error,
        input string       test_name

    );

        @(negedge clk);

        addr       = test_addr;
        write_data = data;
        mem_size   = size;

        mem_read   = 0;
        mem_write  = 1;

        @(posedge clk);
        #1;

        check_result(
            (addr_error === expected_error) &&
            (read_data === 32'd0),
            test_name
        );

        @(negedge clk);

        mem_write = 0;

    endtask

    // Load task
    task automatic load(

        input logic [31:0] test_addr,
        input logic [1:0]  size,
        input logic        unsign,
        input logic [31:0] expected_data,
        input logic        expected_error,
        input string       test_name

    );

        @(negedge clk);

        addr          = test_addr;
        mem_size      = size;
        load_unsigned = unsign;

        mem_read      = 1;
        mem_write     = 0;

        // Check before next rising clock edge
        // to verify asynchronous read operation
        #1;

        check_result(
            (read_data === expected_data) &&
            (addr_error === expected_error),
            test_name
        );

        mem_read = 0;

    endtask

    initial begin

        rst_n         = 1;
        mem_read      = 0;
        mem_write     = 0;
        addr          = 0;
        write_data    = 0;
        mem_size      = WORD;
        load_unsigned = 0;

        reset_dut();

        // 1. Reset verification
        load(0, WORD, 0, 0, 0,
             "RESET_MEMORY");

        // 2-3. Store word and load word
        store(0, 32'h12345678, WORD, 0,
              "SW_BASIC");

        load(0, WORD, 0, 32'h12345678, 0,
             "LW_BASIC");

        // 4-7. Little-endian verification
        load(0, BYTE, 1, 32'h78, 0,
             "LITTLE_ENDIAN_BYTE_0");

        load(1, BYTE, 1, 32'h56, 0,
             "LITTLE_ENDIAN_BYTE_1");

        load(2, BYTE, 1, 32'h34, 0,
             "LITTLE_ENDIAN_BYTE_2");

        load(3, BYTE, 1, 32'h12, 0,
             "LITTLE_ENDIAN_BYTE_3");

        // 8-10. Signed and unsigned byte loads
        store(4, 32'hFFFFFF80, BYTE, 0,
              "SB_NEGATIVE");

        load(4, BYTE, 0, 32'hFFFFFF80, 0,
             "LB_NEGATIVE");

        load(4, BYTE, 1, 32'h00000080, 0,
             "LBU_NEGATIVE");

        // 11-13. Signed and unsigned halfwords
        store(8, 32'h00008001, HALF, 0,
              "SH_NEGATIVE");

        load(8, HALF, 0, 32'hFFFF8001, 0,
             "LH_NEGATIVE");

        load(8, HALF, 1, 32'h00008001, 0,
             "LHU_NEGATIVE");

        // 14-16. Positive signed loads
        store(12, 32'h00007F7F, HALF, 0,
              "SH_POSITIVE");

        load(12, HALF, 0, 32'h00007F7F, 0,
             "LH_POSITIVE");

        load(12, BYTE, 0, 32'h0000007F, 0,
             "LB_POSITIVE");

        // 17-18. Byte write preserves other bytes
        store(1, 32'h000000AA, BYTE, 0,
              "SB_PARTIAL_UPDATE");

        load(0, WORD, 0, 32'h1234AA78, 0,
             "SB_NEIGHBOR_RETENTION");

        // 19-20. Halfword partial update
        store(2, 32'h0000BEEF, HALF, 0,
              "SH_PARTIAL_UPDATE");

        load(0, WORD, 0, 32'hBEEFAA78, 0,
             "SH_NEIGHBOR_RETENTION");

        // 21-22. Maximum word value
        store(16, 32'hFFFFFFFF, WORD, 0,
              "SW_MAX_VALUE");

        load(16, WORD, 0, 32'hFFFFFFFF, 0,
             "LW_MAX_VALUE");

        // 23-24. Overwrite with zero
        store(16, 32'd0, WORD, 0,
              "SW_ZERO");

        load(16, WORD, 0, 32'd0, 0,
             "LW_ZERO");

        // 25-28. Misaligned accesses
        load(1, HALF, 0, 0, 1,
             "MISALIGNED_LH");

        load(2, WORD, 0, 0, 1,
             "MISALIGNED_LW");

        store(1, 32'hFFFF, HALF, 1,
              "MISALIGNED_SH");

        store(2, 32'hFFFFFFFF, WORD, 1,
              "MISALIGNED_SW");

        // 29. Invalid stores must not modify memory
        load(0, WORD, 0, 32'hBEEFAA78, 0,
             "INVALID_STORE_RETENTION");

        // 30-31. Last valid byte
        store(4095, 32'hAB, BYTE, 0,
              "LAST_BYTE_STORE");

        load(4095, BYTE, 1, 32'hAB, 0,
             "LAST_BYTE_LOAD");

        // 32-33. Last valid halfword
        store(4094, 32'hCDEF, HALF, 0,
              "LAST_HALF_STORE");

        load(4094, HALF, 1, 32'hCDEF, 0,
             "LAST_HALF_LOAD");

        // 34-35. Last valid word
        store(4092, 32'hDEADBEEF, WORD, 0,
              "LAST_WORD_STORE");

        load(4092, WORD, 0, 32'hDEADBEEF, 0,
             "LAST_WORD_LOAD");

        // 36-38. Out-of-range accesses
        load(4096, BYTE, 1, 0, 1,
             "OUT_OF_RANGE_LOAD");

        store(4096, 32'hFFFFFFFF, WORD, 1,
              "OUT_OF_RANGE_STORE");

        load(32'hFFFFFFFC, WORD, 0, 0, 1,
             "MAX_ADDRESS_ERROR");

        // 39-40. Invalid memory size
        load(0, 2'b11, 0, 0, 1,
             "INVALID_LOAD_SIZE");

        store(0, 32'hFFFFFFFF, 2'b11, 1,
              "INVALID_STORE_SIZE");

        // 41. Read disabled and no active request
        @(negedge clk);

        addr          = 32'hFFFFFFFF;
        mem_read      = 0;
        mem_write     = 0;
        mem_size      = 2'b11;

        #1;

        check_result(
            (read_data === 32'd0) &&
            (addr_error === 1'b0),
            "MEMORY_IDLE"
        );

        // 42. Write disabled
        @(negedge clk);

        addr       = 0;
        write_data = 32'hFFFFFFFF;
        mem_size   = WORD;
        mem_read   = 0;
        mem_write  = 0;

        @(posedge clk);
        #1;

        load(0, WORD, 0, 32'hBEEFAA78, 0,
             "WRITE_DISABLED_RETENTION");

        // 43. Conflicting read and write request
        @(negedge clk);

        addr       = 0;
        mem_size   = WORD;
        write_data = 32'hFFFFFFFF;
        mem_read   = 1;
        mem_write  = 1;

        @(posedge clk);
        #1;

        check_result(
            (addr_error === 1'b1) &&
            (read_data === 32'd0),
            "READ_WRITE_CONFLICT"
        );

        @(negedge clk);

        mem_read  = 0;
        mem_write = 0;

        // 44. Conflict must not corrupt memory
        load(0, WORD, 0, 32'hBEEFAA78, 0,
             "CONFLICT_RETENTION");

        // 45. Boundary data retention
        load(4092, WORD, 0, 32'hDEADBEEF, 0,
             "BOUNDARY_RETENTION");

        // Reset after memory operations
        reset_dut();

        // 46-48. Verify reset recovery
        load(0, WORD, 0, 0, 0,
             "RESET_FIRST_WORD");

        load(8, WORD, 0, 0, 0,
             "RESET_MIDDLE_WORD");

        load(4092, WORD, 0, 0, 0,
             "RESET_LAST_WORD");

        $display("================================");
        $display(" DATA MEMORY VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Data memory verification failed");

        $finish;

    end

endmodule

