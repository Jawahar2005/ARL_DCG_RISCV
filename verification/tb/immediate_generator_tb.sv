
`timescale 1ns/1ps

module immediate_generator_tb;

    logic [31:0] instruction;
    logic [2:0]  imm_sel;
    logic [31:0] imm_out;

    int pass_count = 0;
    int fail_count = 0;

    immediate_generator dut (

        .instruction (instruction),
        .imm_sel     (imm_sel),
        .imm_out     (imm_out)

    );

    task automatic check(

        input logic [31:0] instr,
        input logic [2:0]  sel,
        input logic [31:0] expected,
        input string       test_name

    );

        instruction = instr;
        imm_sel     = sel;

        #10;

        if (imm_out === expected) begin

            pass_count++;

            $display(
                "PASS: %s Instr=%h Imm=%h",
                test_name, instruction, imm_out
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%h Actual=%h",
                test_name, expected, imm_out
            );

        end

    endtask

    initial begin

        // =============================
        // I-type immediate tests
        // =============================

        check(32'h00A00293, 3'd0,
              32'd10, "I_POSITIVE");

        check(32'hFF600293, 3'd0,
              32'hFFFFFFF6, "I_NEGATIVE");

        check(32'h00000293, 3'd0,
              32'd0, "I_ZERO");

        check(32'h7FF00293, 3'd0,
              32'd2047, "I_MAX");

        check(32'h80000293, 3'd0,
              32'hFFFFF800, "I_MIN");

        // =============================
        // S-type immediate tests
        // =============================

        check(32'h00502823, 3'd1,
              32'd16, "S_POSITIVE");

        check(32'hFE502823, 3'd1,
              32'hFFFFFFF0, "S_NEGATIVE");

        check(32'h00502023, 3'd1,
              32'd0, "S_ZERO");

        check(32'h7E502FA3, 3'd1,
              32'd2047, "S_MAX");

        check(32'h80502023, 3'd1,
              32'hFFFFF800, "S_MIN");

        // =============================
        // B-type immediate tests
        // =============================

        check(32'h00000463, 3'd2,
              32'd8, "B_POSITIVE");

        check(32'hFE000CE3, 3'd2,
              32'hFFFFFFF8, "B_NEGATIVE");

        check(32'h00000063, 3'd2,
              32'd0, "B_ZERO");

        check(32'h7E000FE3, 3'd2,
              32'd4094, "B_MAX");

        check(32'h80000063, 3'd2,
              32'hFFFFF000, "B_MIN");

        // =============================
        // U-type immediate tests
        // =============================

        check(32'h123452B7, 3'd3,
              32'h12345000, "U_LUI");

        check(32'hABCDE297, 3'd3,
              32'hABCDE000, "U_AUIPC");

        check(32'h000002B7, 3'd3,
              32'd0, "U_ZERO");

        check(32'hFFFFF2B7, 3'd3,
              32'hFFFFF000, "U_MAX");

        check(32'h800002B7, 3'd3,
              32'h80000000, "U_MSB");

        // =============================
        // J-type immediate tests
        // =============================

        check(32'h010000EF, 3'd4,
              32'd16, "J_POSITIVE");

        check(32'hFF1FF0EF, 3'd4,
              32'hFFFFFFF0, "J_NEGATIVE");

        check(32'h000000EF, 3'd4,
              32'd0, "J_ZERO");

        check(32'h7FFFF0EF, 3'd4,
              32'd1048574, "J_MAX");

        check(32'h800000EF, 3'd4,
              32'hFFF00000, "J_MIN");

        // =============================
        // Invalid selection tests
        // =============================

        check(32'hFFFFFFFF, 3'd5,
              32'd0, "INVALID_SEL_5");

        check(32'hFFFFFFFF, 3'd6,
              32'd0, "INVALID_SEL_6");

        check(32'hFFFFFFFF, 3'd7,
              32'd0, "INVALID_SEL_7");

        $display("================================");
        $display(" IMMEDIATE GENERATOR REPORT");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Immediate generator failed");

        $finish;

    end

endmodule

