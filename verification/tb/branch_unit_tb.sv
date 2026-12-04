
`timescale 1ns/1ps

module branch_unit_tb;

    logic        ex_valid;
    logic        branch;
    logic        jump;
    logic        jalr;

    logic [2:0]  funct3;

    logic [31:0] pc;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    logic [31:0] imm_out;

    logic        branch_taken;
    logic        redirect_valid;
    logic [31:0] redirect_pc;

    logic        target_misaligned;
    logic        illegal;

    int pass_count = 0;
    int fail_count = 0;

    branch_unit dut (

        .ex_valid          (ex_valid),

        .branch            (branch),
        .jump              (jump),
        .jalr              (jalr),

        .funct3            (funct3),

        .pc                (pc),
        .rs1_data          (rs1_data),
        .rs2_data          (rs2_data),
        .imm_out           (imm_out),

        .branch_taken      (branch_taken),

        .redirect_valid    (redirect_valid),
        .redirect_pc       (redirect_pc),

        .target_misaligned (target_misaligned),
        .illegal           (illegal)

    );

    // Common self-checking task
    task automatic check(

        input logic        valid_in,
        input logic        branch_in,
        input logic        jump_in,
        input logic        jalr_in,

        input logic [2:0]  f3,

        input logic [31:0] pc_in,
        input logic [31:0] a,
        input logic [31:0] b,
        input logic [31:0] imm,

        input logic        exp_taken,
        input logic        exp_redirect,
        input logic [31:0] exp_target,
        input logic        exp_misaligned,
        input logic        exp_illegal,

        input string       test_name

    );

        ex_valid = valid_in;

        branch   = branch_in;
        jump     = jump_in;
        jalr     = jalr_in;

        funct3   = f3;

        pc       = pc_in;
        rs1_data = a;
        rs2_data = b;
        imm_out  = imm;

        #10;

        if ((branch_taken === exp_taken) &&
            (redirect_valid === exp_redirect) &&
            (redirect_pc === exp_target) &&
            (target_misaligned === exp_misaligned) &&
            (illegal === exp_illegal)) begin

            pass_count++;

            $display(
                "PASS: %s Taken=%b Redirect=%b PC=%h",
                test_name,
                branch_taken,
                redirect_valid,
                redirect_pc
            );

        end
        else begin

            fail_count++;

            $error("FAIL: %s", test_name);

            $display(
                "Taken: Expected=%b Actual=%b",
                exp_taken, branch_taken
            );

            $display(
                "Redirect: Expected=%b Actual=%b",
                exp_redirect, redirect_valid
            );

            $display(
                "Target: Expected=%h Actual=%h",
                exp_target, redirect_pc
            );

            $display(
                "Misaligned: Expected=%b Actual=%b",
                exp_misaligned, target_misaligned
            );

            $display(
                "Illegal: Expected=%b Actual=%b",
                exp_illegal, illegal
            );

        end

    endtask

    // Simplified conditional branch test task
    task automatic check_branch(

        input logic [2:0]  f3,
        input logic [31:0] a,
        input logic [31:0] b,
        input logic        expected_taken,
        input string       test_name

    );

        check(
            1, 1, 0, 0,
            f3,
            32'h00000100,
            a, b, 32'd16,
            expected_taken,
            expected_taken,
            expected_taken ?
                32'h00000110 : 32'd0,
            0, 0,
            test_name
        );

    endtask

    initial begin

        // ============================
        // BEQ tests
        // ============================

        check_branch(3'b000, 10, 10,
                     1, "BEQ_TAKEN");

        check_branch(3'b000, 10, 20,
                     0, "BEQ_NOT_TAKEN");

        // ============================
        // BNE tests
        // ============================

        check_branch(3'b001, 10, 20,
                     1, "BNE_TAKEN");

        check_branch(3'b001, 10, 10,
                     0, "BNE_NOT_TAKEN");

        // ============================
        // BLT signed tests
        // ============================

        check_branch(3'b100, 10, 20,
                     1, "BLT_TAKEN");

        check_branch(3'b100, 20, 10,
                     0, "BLT_NOT_TAKEN");

        check_branch(3'b100,
                     32'hFFFFFFFF, 1,
                     1, "BLT_NEGATIVE");

        check_branch(3'b100, 10, 10,
                     0, "BLT_EQUAL");

        // ============================
        // BGE signed tests
        // ============================

        check_branch(3'b101, 20, 10,
                     1, "BGE_TAKEN");

        check_branch(3'b101, 10, 20,
                     0, "BGE_NOT_TAKEN");

        check_branch(3'b101, 10, 10,
                     1, "BGE_EQUAL");

        check_branch(3'b101,
                     32'hFFFFFFFF, 1,
                     0, "BGE_NEGATIVE");

        // ============================
        // BLTU unsigned tests
        // ============================

        check_branch(3'b110, 10, 20,
                     1, "BLTU_TAKEN");

        check_branch(3'b110, 20, 10,
                     0, "BLTU_NOT_TAKEN");

        check_branch(3'b110,
                     32'hFFFFFFFF, 1,
                     0, "BLTU_UNSIGNED_BOUNDARY");

        check_branch(3'b110, 10, 10,
                     0, "BLTU_EQUAL");

        // ============================
        // BGEU unsigned tests
        // ============================

        check_branch(3'b111, 20, 10,
                     1, "BGEU_TAKEN");

        check_branch(3'b111, 10, 20,
                     0, "BGEU_NOT_TAKEN");

        check_branch(3'b111, 10, 10,
                     1, "BGEU_EQUAL");

        check_branch(3'b111,
                     32'hFFFFFFFF, 1,
                     1, "BGEU_UNSIGNED_BOUNDARY");

        // ============================
        // Signed boundary comparisons
        // ============================

        check_branch(3'b100,
                     32'h80000000,
                     32'h7FFFFFFF,
                     1, "SIGNED_MIN_MAX");

        check_branch(3'b110,
                     32'h80000000,
                     32'h7FFFFFFF,
                     0, "UNSIGNED_MIN_MAX");

        // ============================
        // Branch target calculation
        // ============================

        check(1, 1, 0, 0, 3'b000,
              32'h100, 5, 5, 32'd32,
              1, 1, 32'h120, 0, 0,
              "FORWARD_BRANCH");

        check(1, 1, 0, 0, 3'b000,
              32'h100, 5, 5, 32'hFFFFFFF0,
              1, 1, 32'hF0, 0, 0,
              "BACKWARD_BRANCH");

        check(1, 1, 0, 0, 3'b000,
              32'h100, 5, 5, 32'd0,
              1, 1, 32'h100, 0, 0,
              "BRANCH_SELF_LOOP");

        // ============================
        // JAL tests
        // ============================

        check(1, 0, 1, 0, 3'b000,
              32'h100, 0, 0, 32'd64,
              1, 1, 32'h140, 0, 0,
              "JAL_FORWARD");

        check(1, 0, 1, 0, 3'b000,
              32'h100, 0, 0, 32'hFFFFFFE0,
              1, 1, 32'hE0, 0, 0,
              "JAL_BACKWARD");

        check(1, 0, 1, 0, 3'b111,
              32'h100, 0, 0, 32'd0,
              1, 1, 32'h100, 0, 0,
              "JAL_FUNCT3_IGNORED");

        // ============================
        // JALR tests
        // ============================

        check(1, 0, 1, 1, 3'b000,
              32'h100, 32'h200, 0, 32'd16,
              1, 1, 32'h210, 0, 0,
              "JALR_BASIC");

        check(1, 0, 1, 1, 3'b000,
              32'h100, 32'h200, 0, 32'd5,
              1, 1, 32'h204, 0, 0,
              "JALR_CLEAR_LSB");

        check(1, 0, 1, 1, 3'b000,
              32'h100, 32'h200, 0,
              32'hFFFFFFF0,
              1, 1, 32'h1F0, 0, 0,
              "JALR_NEGATIVE_OFFSET");

        // ============================
        // Alignment tests
        // ============================

        check(1, 1, 0, 0, 3'b000,
              32'h100, 5, 5, 32'd2,
              1, 0, 0, 1, 0,
              "MISALIGNED_TAKEN_BRANCH");

        check(1, 1, 0, 0, 3'b000,
              32'h100, 5, 6, 32'd2,
              0, 0, 0, 0, 0,
              "MISALIGNED_NOT_TAKEN");

        check(1, 0, 1, 0, 3'b000,
              32'h100, 0, 0, 32'd2,
              1, 0, 0, 1, 0,
              "MISALIGNED_JAL");

        check(1, 0, 1, 1, 3'b000,
              32'h100, 32'h200, 0, 32'd3,
              1, 0, 0, 1, 0,
              "MISALIGNED_JALR");

        // ============================
        // Pipeline validity tests
        // ============================

        check(0, 1, 0, 0, 3'b000,
              32'h100, 5, 5, 32'd16,
              0, 0, 0, 0, 0,
              "INVALID_PIPELINE_BRANCH");

        check(0, 0, 1, 0, 3'b000,
              32'h100, 0, 0, 32'd16,
              0, 0, 0, 0, 0,
              "INVALID_PIPELINE_JUMP");

        check(1, 0, 0, 0, 3'b000,
              32'h100, 5, 5, 32'd16,
              0, 0, 0, 0, 0,
              "NON_BRANCH_INSTRUCTION");

        // ============================
        // Illegal control tests
        // ============================

        check(1, 1, 0, 0, 3'b010,
              32'h100, 5, 5, 32'd16,
              0, 0, 0, 0, 1,
              "INVALID_BRANCH_FUNCT3_2");

        check(1, 1, 0, 0, 3'b011,
              32'h100, 5, 5, 32'd16,
              0, 0, 0, 0, 1,
              "INVALID_BRANCH_FUNCT3_3");

        check(1, 0, 1, 1, 3'b001,
              32'h100, 32'h200, 0, 32'd16,
              0, 0, 0, 0, 1,
              "INVALID_JALR_FUNCT3");

        check(1, 1, 1, 0, 3'b000,
              32'h100, 5, 5, 32'd16,
              0, 0, 0, 0, 1,
              "CONFLICTING_BRANCH_JUMP");

        check(1, 0, 0, 1, 3'b000,
              32'h100, 32'h200, 0, 32'd16,
              0, 0, 0, 0, 1,
              "JALR_WITHOUT_JUMP");

        // ============================
        // Address overflow
        // ============================

        check(1, 0, 1, 0, 3'b000,
              32'hFFFFFFFC, 0, 0, 32'd4,
              1, 1, 32'd0, 0, 0,
              "TARGET_WRAPAROUND");

        // Recovery after illegal operation
        check_branch(3'b000, 5, 5,
                     1, "LEGAL_RECOVERY");

        $display("================================");
        $display(" BRANCH UNIT VERIFICATION");
        $display("================================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count != 0)
            $fatal(1, "Branch unit verification failed");

        $finish;

    end

endmodule

