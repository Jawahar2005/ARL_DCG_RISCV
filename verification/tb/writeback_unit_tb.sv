
`timescale 1ns/1ps

module writeback_unit_tb;

    logic clk;
    logic rst_n;

    logic ex_valid;
    logic ex_commit;
    logic reg_write;
    logic exception;

    logic [1:0] wb_sel;
    logic [4:0] rd_addr;

    logic [31:0] alu_result;
    logic [31:0] mem_read_data;
    logic [31:0] pc_plus4;
    logic [31:0] imm_out;

    logic        wb_we;
    logic [4:0]  wb_rd;
    logic [31:0] wb_data;

    // Register file read interface
    logic [4:0]  rs1_addr;
    logic [4:0]  rs2_addr;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;

    int pass_count = 0;
    int fail_count = 0;

    localparam WB_ALU = 2'd0,
               WB_MEM = 2'd1,
               WB_PC4 = 2'd2,
               WB_IMM = 2'd3;

    // Writeback Unit
    writeback_unit dut (

        .ex_valid      (ex_valid),
        .ex_commit     (ex_commit),
        .reg_write     (reg_write),
        .exception     (exception),

        .wb_sel        (wb_sel),
        .rd_addr       (rd_addr),

        .alu_result    (alu_result),
        .mem_read_data (mem_read_data),
        .pc_plus4      (pc_plus4),
        .imm_out       (imm_out),

        .wb_we         (wb_we),
        .wb_rd         (wb_rd),
        .wb_data       (wb_data)

    );

    // Existing Register File integration
    register_file rf_dut (

        .clk        (clk),
        .rst_n      (rst_n),

        .write_en   (wb_we),

        .rs1_addr   (rs1_addr),
        .rs2_addr   (rs2_addr),
        .rd_addr    (wb_rd),

        .write_data (wb_data),

        .rs1_data   (rs1_data),
        .rs2_data   (rs2_data)

    );

    // Clock generation: 100 MHz
    initial clk = 0;

    always #5 clk = ~clk;

    // Common result checker
    task automatic check_result(

        input logic  condition,
        input string test_name

    );

        if (condition === 1'b1) begin

            pass_count++;

            $display(
                "PASS: %s WE=%b RD=%0d DATA=%h",
                test_name, wb_we, wb_rd, wb_data
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s WE=%b RD=%0d DATA=%h",
                test_name, wb_we, wb_rd, wb_data
            );

        end

    endtask

    // Apply writeback inputs and verify outputs
    task automatic check(

        input logic        valid_in,
        input logic        commit_in,
        input logic        write_in,
        input logic        exception_in,

        input logic [1:0]  sel,
        input logic [4:0]  rd,

        input logic        expected_we,
        input logic [31:0] expected_data,

        input string       test_name

    );

        @(negedge clk);

        ex_valid  = valid_in;
        ex_commit = commit_in;
        reg_write = write_in;
        exception = exception_in;

        wb_sel    = sel;
        rd_addr   = rd;

        #1;

        check_result(

            (wb_we   === expected_we) &&
            (wb_rd   === rd) &&
            (wb_data === expected_data),

            test_name

        );

        // Allow register file write
        @(posedge clk);
        #1;

        // Prevent repeated writes
        @(negedge clk);

        ex_commit = 0;

    endtask

    // Check actual register file contents
    task automatic check_register(

        input logic [4:0]  addr,
        input logic [31:0] expected_data,
        input string       test_name

    );

        rs1_addr = addr;

        #1;

        check_result(

            (rs1_data === expected_data),
            test_name

        );

        if (rs1_data !== expected_data)

            $display(
                "Register x%0d Expected=%h Actual=%h",
                addr, expected_data, rs1_data
            );

    endtask

    initial begin

        rst_n         = 1;

        ex_valid      = 0;
        ex_commit     = 0;
        reg_write     = 0;
        exception     = 0;

        wb_sel        = WB_ALU;
        rd_addr       = 0;

        alu_result    = 32'h0000001E;
        mem_read_data = 32'hDEADBEEF;
        pc_plus4      = 32'h00000104;
        imm_out       = 32'h12345000;

        rs1_addr      = 0;
        rs2_addr      = 0;

        // Reset register file
        @(negedge clk);
        rst_n = 0;

        repeat (2) @(negedge clk);

        rst_n = 1;

        // ============================
        // Writeback source selection
        // ============================

        // Tests 1-2: ALU result
        check(1, 1, 1, 0, WB_ALU, 5,
              1, 32'h0000001E,
              "ALU_WRITEBACK");

        check_register(5, 32'h0000001E,
                       "ALU_REGISTER_UPDATE");

        // Tests 3-4: Memory result
        check(1, 1, 1, 0, WB_MEM, 6,
              1, 32'hDEADBEEF,
              "MEMORY_WRITEBACK");

        check_register(6, 32'hDEADBEEF,
                       "MEMORY_REGISTER_UPDATE");

        // Tests 5-6: PC + 4
        check(1, 1, 1, 0, WB_PC4, 1,
              1, 32'h00000104,
              "JAL_WRITEBACK");

        check_register(1, 32'h00000104,
                       "JAL_REGISTER_UPDATE");

        // Tests 7-8: Immediate
        check(1, 1, 1, 0, WB_IMM, 7,
              1, 32'h12345000,
              "LUI_WRITEBACK");

        check_register(7, 32'h12345000,
                       "LUI_REGISTER_UPDATE");

        // ============================
        // Write suppression tests
        // ============================

        // Tests 9-10: Invalid pipeline entry
        check(0, 1, 1, 0, WB_MEM, 5,
              0, 32'hDEADBEEF,
              "INVALID_EX_STAGE");

        check_register(5, 32'h0000001E,
                       "INVALID_EX_RETENTION");

        // Tests 11-12: Execution not committed
        check(1, 0, 1, 0, WB_MEM, 5,
              0, 32'hDEADBEEF,
              "COMMIT_DISABLED");

        check_register(5, 32'h0000001E,
                       "COMMIT_DISABLED_RETENTION");

        // Tests 13-14: Register write disabled
        check(1, 1, 0, 0, WB_MEM, 5,
              0, 32'hDEADBEEF,
              "REG_WRITE_DISABLED");

        check_register(5, 32'h0000001E,
                       "REG_WRITE_DISABLED_RETENTION");

        // Tests 15-16: Exception suppression
        check(1, 1, 1, 1, WB_MEM, 5,
              0, 32'hDEADBEEF,
              "EXCEPTION_WRITE_SUPPRESSION");

        check_register(5, 32'h0000001E,
                       "EXCEPTION_RETENTION");

        // Tests 17-18: x0 protection
        check(1, 1, 1, 0, WB_MEM, 0,
              0, 32'hDEADBEEF,
              "X0_WRITE_SUPPRESSION");

        check_register(0, 32'd0,
                       "X0_RETENTION");

        // ============================
        // Instruction-specific tests
        // ============================

        // Test 19: Store does not write RD
        check(1, 1, 0, 0, WB_ALU, 8,
              0, 32'h0000001E,
              "STORE_NO_WRITEBACK");

        // Test 20: Branch does not write RD
        check(1, 1, 0, 0, WB_ALU, 9,
              0, 32'h0000001E,
              "BRANCH_NO_WRITEBACK");

        // Test 21: NOP destination is x0
        check(1, 1, 1, 0, WB_ALU, 0,
              0, 32'h0000001E,
              "NOP_NO_REGISTER_WRITE");

        // Tests 22-23: Faulting jump
        check(1, 1, 1, 1, WB_PC4, 1,
              0, 32'h00000104,
              "FAULTING_JUMP");

        check_register(1, 32'h00000104,
                       "FAULTING_JUMP_RETENTION");

        // ============================
        // Boundary data tests
        // ============================

        alu_result = 32'hFFFFFFFF;

        // Tests 24-25: Maximum data and RD
        check(1, 1, 1, 0, WB_ALU, 31,
              1, 32'hFFFFFFFF,
              "MAX_DATA_MAX_RD");

        check_register(31, 32'hFFFFFFFF,
                       "MAX_RD_UPDATE");

        alu_result = 32'd0;

        // Tests 26-27: Zero overwrite
        check(1, 1, 1, 0, WB_ALU, 31,
              1, 32'd0,
              "ZERO_DATA_WRITEBACK");

        check_register(31, 32'd0,
                       "ZERO_DATA_UPDATE");

        mem_read_data = 32'hFFFFFF80;

        // Tests 28-29: Signed load result
        check(1, 1, 1, 0, WB_MEM, 10,
              1, 32'hFFFFFF80,
              "SIGNED_LOAD_WRITEBACK");

        check_register(10, 32'hFFFFFF80,
                       "SIGNED_LOAD_UPDATE");

        // ============================
        // Redundant write test
        // ============================

        // Tests 30-31:
        // Baseline must permit same-data writes
        check(1, 1, 1, 0, WB_MEM, 10,
              1, 32'hFFFFFF80,
              "REDUNDANT_BASELINE_WRITE");

        check_register(10, 32'hFFFFFF80,
                       "REDUNDANT_WRITE_RETENTION");

        // ============================
        // Recovery after blocked write
        // ============================

        alu_result = 32'h00000064;

        // Tests 32-33: Valid write recovery
        check(1, 1, 1, 0, WB_ALU, 5,
              1, 32'h00000064,
              "LEGAL_WRITE_RECOVERY");

        check_register(5, 32'h00000064,
                       "RECOVERY_REGISTER_UPDATE");

        // Tests 34-35:
        // Simultaneous blocking conditions
        check(0, 0, 0, 1, WB_IMM, 5,
              0, 32'h12345000,
              "MULTIPLE_BLOCKING_CONDITIONS");

        check_register(5, 32'h00000064,
                       "MULTIPLE_BLOCKING_RETENTION");

        // ============================
        // Final verification report
        // ============================

        $display("================================");
        $display(" WRITEBACK UNIT VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Writeback verification failed");

        $finish;

    end

endmodule

