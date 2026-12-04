
`timescale 1ns/1ps

module operand_isolation_unit_tb;

    logic isolation_en;
    logic ex_valid;
    logic ex_illegal;

    logic [8:0] ex_resource_mask;

    logic [31:0] alu_a_in;
    logic [31:0] alu_b_in;
    logic [3:0] alu_ctrl_in;

    logic [31:0] branch_rs1_in;
    logic [31:0] branch_rs2_in;
    logic [31:0] branch_pc_in;
    logic [31:0] branch_imm_in;
    logic [2:0] branch_funct3_in;

    logic [31:0] mem_addr_in;
    logic [31:0] store_data_in;

    logic [31:0] alu_a_out;
    logic [31:0] alu_b_out;
    logic [3:0] alu_ctrl_out;

    logic [31:0] branch_rs1_out;
    logic [31:0] branch_rs2_out;
    logic [31:0] branch_pc_out;
    logic [31:0] branch_imm_out;
    logic [2:0] branch_funct3_out;

    logic [31:0] mem_addr_out;
    logic [31:0] store_data_out;

    logic alu_active;
    logic branch_active;
    logic mem_active;
    logic store_active;

    logic [3:0] isolated_mask;

    int pass_count = 0;
    int fail_count = 0;

    logic [255:0] raw_data;
    logic [255:0] isolated_data;

    logic [255:0] previous_raw;
    logic [255:0] previous_isolated;

    int raw_transitions = 0;
    int isolated_transitions = 0;

    operand_isolation_unit dut (.*);

    // =====================================
    // 1. ACTIVITY MEASUREMENT VECTORS
    // =====================================

    assign raw_data = {

        alu_a_in,
        alu_b_in,

        branch_rs1_in,
        branch_rs2_in,
        branch_pc_in,
        branch_imm_in,

        mem_addr_in,
        store_data_in

    };

    assign isolated_data = {

        alu_a_out,
        alu_b_out,

        branch_rs1_out,
        branch_rs2_out,
        branch_pc_out,
        branch_imm_out,

        mem_addr_out,
        store_data_out

    };

    // =====================================
    // 2. CHECK TASK
    // =====================================

    task automatic check(

        input logic condition,
        input string name,
        input bit verbose = 1

    );

        if (condition === 1'b1) begin

            pass_count++;

            if (verbose)
                $display("PASS: %s", name);

        end
        else begin

            fail_count++;

            $error("FAIL: %s", name);

        end

    endtask

    // =====================================
    // 3. INITIALIZE INPUTS
    // =====================================

    task automatic defaults();

        isolation_en = 1;
        ex_valid = 1;
        ex_illegal = 0;

        ex_resource_mask = 9'b111111111;

        alu_a_in = 32'h12345678;
        alu_b_in = 32'hABCDEF01;
        alu_ctrl_in = 4'h7;

        branch_rs1_in = 32'h11223344;
        branch_rs2_in = 32'h55667788;
        branch_pc_in  = 32'h00000100;
        branch_imm_in = 32'hFFFFFFF8;
        branch_funct3_in = 3'h5;

        mem_addr_in = 32'h00000200;
        store_data_in = 32'hDEADBEEF;

    endtask

    // =====================================
    // 4. REFERENCE CHECKER
    // =====================================

    task automatic verify_outputs(

        input string name,
        input bit verbose = 1

    );

        logic a, b, m, s;
        logic pa, pb, pm, ps;

        #1;

        a = ex_valid &&
            !ex_illegal &&
            ex_resource_mask[3];

        b = ex_valid &&
            !ex_illegal &&
            ex_resource_mask[2];

        m = ex_valid &&
            !ex_illegal &&
            ex_resource_mask[1];

        s = m && ex_resource_mask[0];

        pa = !isolation_en || a;
        pb = !isolation_en || b;
        pm = !isolation_en || m;
        ps = !isolation_en || s;

        check(

            ({alu_active, branch_active,
              mem_active, store_active}
              === {a,b,m,s}) &&

            (alu_a_out ===
                (pa ? alu_a_in : 32'd0)) &&

            (alu_b_out ===
                (pa ? alu_b_in : 32'd0)) &&

            (alu_ctrl_out ===
                (pa ? alu_ctrl_in : 4'd0)) &&

            (branch_rs1_out ===
                (pb ? branch_rs1_in : 32'd0)) &&

            (branch_rs2_out ===
                (pb ? branch_rs2_in : 32'd0)) &&

            (branch_pc_out ===
                (pb ? branch_pc_in : 32'd0)) &&

            (branch_imm_out ===
                (pb ? branch_imm_in : 32'd0)) &&

            (branch_funct3_out ===
                (pb ? branch_funct3_in : 3'd0)) &&

            (mem_addr_out ===
                (pm ? mem_addr_in : 32'd0)) &&

            (store_data_out ===
                (ps ? store_data_in : 32'd0)) &&

            (isolated_mask ===
                (isolation_en ?
                    {!a,!b,!m,!s} : 4'b0000)),

            name,
            verbose

        );

    endtask

    // =====================================
    // 5. MAIN VERIFICATION
    // =====================================

    initial begin

        $display("==============================");
        $display(" OPERAND ISOLATION UNIT TEST");
        $display("==============================");

        // T01: All resources active

        defaults();

        verify_outputs("T01_ALL_ACTIVE");

        // T02: All resources inactive

        ex_resource_mask = 0;

        verify_outputs("T02_ALL_INACTIVE");

        // T03: Isolation disabled

        isolation_en = 0;

        verify_outputs("T03_BYPASS");

        // T04: ADD

        defaults();
        ex_resource_mask = 9'b110011000;

        verify_outputs("T04_ADD");

        // T05: ADDI

        ex_resource_mask = 9'b101011000;

        verify_outputs("T05_ADDI");

        // T06: LUI

        ex_resource_mask = 9'b001010000;

        verify_outputs("T06_LUI");

        // T07: AUIPC

        ex_resource_mask = 9'b001111000;

        verify_outputs("T07_AUIPC");

        // T08: Branch

        ex_resource_mask = 9'b111100100;

        verify_outputs("T08_BEQ");

        // T09: JAL

        ex_resource_mask = 9'b001110100;

        verify_outputs("T09_JAL");

        // T10: JALR

        ex_resource_mask = 9'b101110100;

        verify_outputs("T10_JALR");

        // T11: Load

        ex_resource_mask = 9'b101011010;

        verify_outputs("T11_LOAD");

        // T12: Store

        ex_resource_mask = 9'b111001011;

        verify_outputs("T12_STORE");

        // T13: NOP

        ex_resource_mask = 0;

        verify_outputs("T13_NOP");

        // T14: Invalid EX instruction

        defaults();
        ex_valid = 0;

        verify_outputs("T14_INVALID");

        // T15: Illegal EX instruction

        defaults();
        ex_illegal = 1;

        verify_outputs("T15_ILLEGAL");

        // T16: Store-data bit without memory

        defaults();
        ex_resource_mask = 9'b000000001;

        verify_outputs("T16_STORE_WITHOUT_MEMORY");

        // T17: Invalid instruction in bypass mode

        defaults();
        isolation_en = 0;
        ex_valid = 0;

        verify_outputs("T17_INVALID_BYPASS");

        // T18: Illegal instruction in bypass mode

        defaults();
        isolation_en = 0;
        ex_illegal = 1;

        verify_outputs("T18_ILLEGAL_BYPASS");

        // =================================
        // 6. EXHAUSTIVE VERIFICATION
        // =================================

        defaults();

        for (int c = 0; c < 8; c++) begin

            {isolation_en, ex_valid, ex_illegal}
                = c[2:0];

            for (int m = 0; m < 512; m++) begin

                ex_resource_mask = m[8:0];

                verify_outputs(

                    $sformatf(
                        "CONTROL_%0d_MASK_%0d", c,m
                    ),

                    0

                );

            end

            $display(
                "Completed control combination %0d",
                c
            );

        end

        // =================================
        // 7. CONTROLLED SWITCHING TEST
        // =================================

        defaults();

        // Only ALU active.

        ex_resource_mask = 9'b110011000;

        alu_a_in = 0;
        alu_b_in = 0;

        branch_rs1_in = 0;
        branch_rs2_in = 0;
        branch_pc_in = 0;
        branch_imm_in = 0;

        mem_addr_in = 0;
        store_data_in = 0;

        #1;

        previous_raw = raw_data;
        previous_isolated = isolated_data;

        raw_transitions = 0;
        isolated_transitions = 0;

        // Complement all 256 raw input bits
        // on each of 100 iterations.

        repeat (100) begin

            alu_a_in = ~alu_a_in;
            alu_b_in = ~alu_b_in;

            branch_rs1_in = ~branch_rs1_in;
            branch_rs2_in = ~branch_rs2_in;
            branch_pc_in  = ~branch_pc_in;
            branch_imm_in = ~branch_imm_in;

            mem_addr_in = ~mem_addr_in;
            store_data_in = ~store_data_in;

            #1;

            raw_transitions +=

                $countones(
                    raw_data ^ previous_raw
                );

            isolated_transitions +=

                $countones(
                    isolated_data ^
                    previous_isolated
                );

            previous_raw = raw_data;

            previous_isolated = isolated_data;

        end

        // =================================
        // 8. ACTIVITY COUNTER CHECKS
        // =================================

        check(

            raw_transitions == 25600,

            "ACTIVITY_RAW_TRANSITIONS"

        );

        check(

            isolated_transitions == 6400,

            "ACTIVITY_ISOLATED_TRANSITIONS"

        );

        check(

            raw_transitions -
            isolated_transitions == 19200,

            "ACTIVITY_SUPPRESSED_TRANSITIONS"

        );

        check(

            branch_rs1_out == 0 &&
            branch_rs2_out == 0 &&
            branch_pc_out == 0 &&
            branch_imm_out == 0 &&
            mem_addr_out == 0 &&
            store_data_out == 0,

            "ACTIVITY_INACTIVE_PATHS_ZERO"

        );

        // =================================
        // 9. FINAL SUMMARY
        // =================================

        $display("==============================");
        $display(" OPERAND ISOLATION SUMMARY");
        $display("==============================");

        $display("Total Tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("Raw Transitions      : %0d",
                 raw_transitions);

        $display("Isolated Transitions : %0d",
                 isolated_transitions);

        $display("Suppressed           : %0d",

            raw_transitions -
            isolated_transitions

        );

        $display("Transition Reduction : %0.2f%%",

            100.0 *
            (raw_transitions -
             isolated_transitions) /
            raw_transitions

        );

        $display("==============================");

        if (fail_count != 0)

            $fatal(1, "OPERAND ISOLATION FAILED");

        $display("OPERAND ISOLATION PASSED");

        $finish;

    end

    initial begin

        #20000;

        $fatal(1, "TESTBENCH TIMEOUT");

    end

endmodule

