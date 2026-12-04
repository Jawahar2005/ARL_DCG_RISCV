
`timescale 1ns/1ps

module instruction_memory_tb;

    logic [31:0] addr;
    logic [31:0] instruction;
    logic        addr_error;

    logic [31:0] relocated_addr;
    logic [31:0] relocated_instruction;
    logic        relocated_error;

    int pass_count = 0;
    int fail_count = 0;

    // Default instruction memory
    instruction_memory #(

        .MEM_DEPTH (1024),
        .BASE_ADDR (32'h00000000),
        .INIT_FILE ("../programs/hex/imem_test.hex")

    ) dut (

        .addr        (addr),
        .instruction (instruction),
        .addr_error  (addr_error)

    );

    // Second instance to verify base address
    // parameterization
    instruction_memory #(

        .MEM_DEPTH (1024),
        .BASE_ADDR (32'h80000000),
        .INIT_FILE ("../programs/hex/imem_test.hex")

    ) relocated_dut (

        .addr        (relocated_addr),
        .instruction (relocated_instruction),
        .addr_error  (relocated_error)

    );

    // Self-checking task
    task automatic check(

        input logic [31:0] test_addr,
        input logic [31:0] expected_instr,
        input logic        expected_error,
        input string       test_name,
        input bit          relocated = 0

    );

        logic [31:0] actual_instr;
        logic        actual_error;

        if (relocated)
            relocated_addr = test_addr;
        else
            addr = test_addr;

        #10;

        if (relocated) begin

            actual_instr = relocated_instruction;
            actual_error = relocated_error;

        end
        else begin

            actual_instr = instruction;
            actual_error = addr_error;

        end

        if ((actual_instr === expected_instr) &&
            (actual_error === expected_error)) begin

            pass_count++;

            $display(
                "PASS: %s Addr=%h Instr=%h Error=%b",
                test_name,
                test_addr,
                actual_instr,
                actual_error
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Addr=%h Expected=%h Actual=%h",
                test_name,
                test_addr,
                expected_instr,
                actual_instr
            );

            $display(
                "Expected Error=%b Actual Error=%b",
                expected_error,
                actual_error
            );

        end

    endtask

    initial begin

        addr           = 0;
        relocated_addr = 32'h80000000;

        // Sequential instruction fetch

        check(32'h00000000, 32'h00500093,
              0, "FETCH_ADDI_1");

        check(32'h00000004, 32'h00A00113,
              0, "FETCH_ADDI_2");

        check(32'h00000008, 32'h002081B3,
              0, "FETCH_ADD");

        check(32'h0000000C, 32'h40110233,
              0, "FETCH_SUB");

        check(32'h00000010, 32'h0020F2B3,
              0, "FETCH_AND");

        check(32'h00000014, 32'h0020E333,
              0, "FETCH_OR");

        check(32'h00000018, 32'h0020C3B3,
              0, "FETCH_XOR");

        check(32'h0000001C, 32'h00302023,
              0, "FETCH_SW");

        check(32'h00000020, 32'h00002403,
              0, "FETCH_LW");

        check(32'h00000024, 32'h00000013,
              0, "FETCH_NOP");

        check(32'h00000028, 32'h123454B7,
              0, "FETCH_LUI");

        check(32'h0000002C, 32'h0080056F,
              0, "FETCH_JAL");

        // Uninitialized program locations
        // should contain default NOP

        check(32'h00000030, 32'h00000013,
              0, "DEFAULT_NOP_1");

        check(32'h00000800, 32'h00000013,
              0, "DEFAULT_NOP_2");

        // Nonsequential instruction fetch

        check(32'h00000008, 32'h002081B3,
              0, "BACKWARD_FETCH");

        check(32'h00000028, 32'h123454B7,
              0, "FORWARD_FETCH");

        // Alignment checking

        check(32'h00000001, 32'h00000013,
              1, "MISALIGNED_1");

        check(32'h00000002, 32'h00000013,
              1, "MISALIGNED_2");

        check(32'h00000003, 32'h00000013,
              1, "MISALIGNED_3");

        // Memory boundary checking

        check(32'h00000FFC, 32'h00100593,
              0, "LAST_VALID_ADDRESS");

        check(32'h00001000, 32'h00000013,
              1, "OUT_OF_RANGE");

        check(32'hFFFFFFFC, 32'h00000013,
              1, "MAX_ADDRESS_ERROR");

        // Recovery after invalid address

        check(32'h00000000, 32'h00500093,
              0, "ERROR_RECOVERY");

        // Relocated instruction memory tests

        check(32'h80000000, 32'h00500093,
              0, "RELOCATED_FIRST", 1);

        check(32'h80000008, 32'h002081B3,
              0, "RELOCATED_ADD", 1);

        check(32'h7FFFFFFC, 32'h00000013,
              1, "BELOW_BASE_ADDRESS", 1);

        check(32'h80000FFC, 32'h00100593,
              0, "RELOCATED_LAST", 1);

        check(32'h80001000, 32'h00000013,
              1, "RELOCATED_OUT_OF_RANGE", 1);

        $display("================================");
        $display(" INSTRUCTION MEMORY REPORT");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Instruction memory verification failed");

        $finish;

    end

endmodule

