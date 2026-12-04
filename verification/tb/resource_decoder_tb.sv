
`timescale 1ns/1ps

module resource_decoder_tb;

    logic [31:0] instruction;

    logic id_valid;
    logic id_illegal;

    logic rs1_required;
    logic rs2_required;
    logic imm_required;
    logic pc_required;
    logic rd_required;

    logic alu_required;
    logic branch_required;
    logic mem_required;
    logic store_data_required;

    logic [8:0] resource_mask;

    int pass_count = 0;
    int fail_count = 0;

    // Expected resource masks

    localparam logic [8:0] MASK_R =
        9'b110011000;

    localparam logic [8:0] MASK_I =
        9'b101011000;

    localparam logic [8:0] MASK_LOAD =
        9'b101011010;

    localparam logic [8:0] MASK_STORE =
        9'b111001011;

    localparam logic [8:0] MASK_BRANCH =
        9'b111100100;

    localparam logic [8:0] MASK_LUI =
        9'b001010000;

    localparam logic [8:0] MASK_AUIPC =
        9'b001111000;

    localparam logic [8:0] MASK_JAL =
        9'b001110100;

    localparam logic [8:0] MASK_JALR =
        9'b101110100;

    localparam logic [8:0] MASK_NONE =
        9'b000000000;

    // Device under test

    resource_decoder dut (

        .instruction(instruction),
        .id_valid(id_valid),
        .id_illegal(id_illegal),

        .rs1_required(rs1_required),
        .rs2_required(rs2_required),
        .imm_required(imm_required),
        .pc_required(pc_required),
        .rd_required(rd_required),

        .alu_required(alu_required),
        .branch_required(branch_required),
        .mem_required(mem_required),
        .store_data_required(store_data_required),

        .resource_mask(resource_mask)

    );

    // =====================================
    // SELF-CHECKING TASK
    // =====================================

    task automatic check (

        input logic [31:0] instr,
        input logic valid,
        input logic illegal,
        input logic [8:0] expected,
        input string test_name

    );

        instruction = instr;
        id_valid    = valid;
        id_illegal  = illegal;

        #10;

        if ((resource_mask === expected) &&

            ({rs1_required,
              rs2_required,
              imm_required,
              pc_required,
              rd_required,
              alu_required,
              branch_required,
              mem_required,
              store_data_required} === expected))

        begin

            pass_count++;

            $display(
                "PASS: %-25s Instr=%h Mask=%09b",
                test_name,
                instruction,
                resource_mask
            );

        end
        else begin

            fail_count++;

            $error(
                "FAIL: %s Expected=%09b Actual=%09b",
                test_name,
                expected,
                resource_mask
            );

        end

    endtask

    // =====================================
    // DIRECTED VERIFICATION
    // =====================================

    initial begin

        $display("====================================");
        $display(" RESOURCE DECODER VERIFICATION");
        $display("====================================");

        // ---------------------------------
        // 1. R-TYPE: 10 instructions
        // ---------------------------------

        check(32'h002081B3, 1, 0, MASK_R, "ADD");
        check(32'h402081B3, 1, 0, MASK_R, "SUB");
        check(32'h0020F1B3, 1, 0, MASK_R, "AND");
        check(32'h0020E1B3, 1, 0, MASK_R, "OR");
        check(32'h0020C1B3, 1, 0, MASK_R, "XOR");
        check(32'h002091B3, 1, 0, MASK_R, "SLL");
        check(32'h0020D1B3, 1, 0, MASK_R, "SRL");
        check(32'h4020D1B3, 1, 0, MASK_R, "SRA");
        check(32'h0020A1B3, 1, 0, MASK_R, "SLT");
        check(32'h0020B1B3, 1, 0, MASK_R, "SLTU");

        // ---------------------------------
        // 2. I-TYPE: 9 instructions
        // ---------------------------------

        check(32'h00A08293, 1, 0, MASK_I, "ADDI");
        check(32'h00A0F293, 1, 0, MASK_I, "ANDI");
        check(32'h00A0E293, 1, 0, MASK_I, "ORI");
        check(32'h00A0C293, 1, 0, MASK_I, "XORI");
        check(32'h00309293, 1, 0, MASK_I, "SLLI");
        check(32'h0030D293, 1, 0, MASK_I, "SRLI");
        check(32'h4030D293, 1, 0, MASK_I, "SRAI");
        check(32'h00A0A293, 1, 0, MASK_I, "SLTI");
        check(32'h00A0B293, 1, 0, MASK_I, "SLTIU");

        // ---------------------------------
        // 3. LOAD: 5 instructions
        // ---------------------------------

        check(32'h00408283, 1, 0, MASK_LOAD, "LB");
        check(32'h00409283, 1, 0, MASK_LOAD, "LH");
        check(32'h0040A283, 1, 0, MASK_LOAD, "LW");
        check(32'h0040C283, 1, 0, MASK_LOAD, "LBU");
        check(32'h0040D283, 1, 0, MASK_LOAD, "LHU");

        // ---------------------------------
        // 4. STORE: 3 instructions
        // ---------------------------------

        check(32'h00308423, 1, 0, MASK_STORE, "SB");
        check(32'h00309423, 1, 0, MASK_STORE, "SH");
        check(32'h0030A423, 1, 0, MASK_STORE, "SW");

        // ---------------------------------
        // 5. BRANCH: 6 instructions
        // ---------------------------------

        check(32'h00208463, 1, 0, MASK_BRANCH, "BEQ");
        check(32'h00209463, 1, 0, MASK_BRANCH, "BNE");
        check(32'h0020C463, 1, 0, MASK_BRANCH, "BLT");
        check(32'h0020D463, 1, 0, MASK_BRANCH, "BGE");
        check(32'h0020E463, 1, 0, MASK_BRANCH, "BLTU");
        check(32'h0020F463, 1, 0, MASK_BRANCH, "BGEU");

        // ---------------------------------
        // 6. UPPER IMMEDIATE: 2 instructions
        // ---------------------------------

        check(32'h123452B7, 1, 0, MASK_LUI, "LUI");
        check(32'h12345297, 1, 0, MASK_AUIPC, "AUIPC");

        // ---------------------------------
        // 7. JUMP: 2 instructions
        // ---------------------------------

        check(32'h010000EF, 1, 0, MASK_JAL, "JAL");
        check(32'h000280E7, 1, 0, MASK_JALR, "JALR");

        // ---------------------------------
        // 8. NOP
        // ---------------------------------

        check(
            32'h00000013, 1, 0,
            MASK_NONE, "CANONICAL_NOP"
        );

        // ---------------------------------
        // 9. INVALID PIPELINE ENTRIES
        // ---------------------------------

        check(
            32'h002081B3, 0, 0,
            MASK_NONE, "INVALID_ADD"
        );

        check(
            32'h0030A423, 0, 0,
            MASK_NONE, "INVALID_STORE"
        );

        check(
            32'h010000EF, 0, 0,
            MASK_NONE, "INVALID_JAL"
        );

        // ---------------------------------
        // 10. ILLEGAL INSTRUCTIONS
        // ---------------------------------

        check(
            32'h022081B3, 1, 1,
            MASK_NONE, "ILLEGAL_MUL"
        );

        check(
            32'h0040B283, 1, 1,
            MASK_NONE, "ILLEGAL_LOAD"
        );

        check(
            32'h0020A463, 1, 1,
            MASK_NONE, "ILLEGAL_BRANCH"
        );

        check(
            32'hFFFFFFFF, 1, 1,
            MASK_NONE, "ILLEGAL_OPCODE"
        );

        // ---------------------------------
        // 11. UNSUPPORTED OPCODES
        // ---------------------------------

        check(
            32'hFFFFFFFF, 1, 0,
            MASK_NONE, "UNSUPPORTED_OPCODE"
        );

        check(
            32'h00000073, 1, 0,
            MASK_NONE, "UNSUPPORTED_SYSTEM"
        );

        // ---------------------------------
        // 12. DESTINATION x0
        // ---------------------------------

        check(
            32'h00208033, 1, 0,
            9'b110001000, "ADD_RD_X0"
        );

        check(
            32'h00A08013, 1, 0,
            9'b101001000, "ADDI_RD_X0"
        );

        check(
            32'h0040A003, 1, 0,
            9'b101001010, "LOAD_RD_X0"
        );

        check(
            32'h12345037, 1, 0,
            9'b001000000, "LUI_RD_X0"
        );

        check(
            32'h12345017, 1, 0,
            9'b001101000, "AUIPC_RD_X0"
        );

        check(
            32'h0100006F, 1, 0,
            9'b001100100, "JAL_RD_X0"
        );

        check(
            32'h00028067, 1, 0,
            9'b101000100, "JALR_RD_X0"
        );

        // ---------------------------------
        // 13. SOURCE x0
        // ---------------------------------

        check(
            32'h000001B3, 1, 0,
            MASK_R, "ADD_BOTH_SOURCES_X0"
        );

        check(
            32'h00500293, 1, 0,
            MASK_I, "ADDI_SOURCE_X0"
        );

        // ---------------------------------
        // 14. COMBINED INVALID AND ILLEGAL
        // ---------------------------------

        check(
            32'hFFFFFFFF, 0, 1,
            MASK_NONE, "INVALID_AND_ILLEGAL"
        );

        // ---------------------------------
        // 15. RECOVERY
        // ---------------------------------

        check(
            32'h0030A423, 1, 0,
            MASK_STORE, "RECOVERY_STORE"
        );

        check(
            32'h123452B7, 1, 0,
            MASK_LUI, "RECOVERY_LUI"
        );

        check(
            32'h002081B3, 1, 0,
            MASK_R, "RECOVERY_ADD"
        );

        // =================================
        // VERIFICATION SUMMARY
        // =================================

        $display("====================================");
        $display(" RESOURCE DECODER SUMMARY");
        $display("====================================");

        $display(
            "Total Tests : %0d",
            pass_count + fail_count
        );

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("====================================");

        if (fail_count != 0)
            $fatal(1, "RESOURCE DECODER FAILED");

        $display("RESOURCE DECODER PASSED");

        $finish;

    end

    // Simulation timeout

    initial begin

        #10000;

        $fatal(1, "RESOURCE DECODER TIMEOUT");

    end

endmodule

