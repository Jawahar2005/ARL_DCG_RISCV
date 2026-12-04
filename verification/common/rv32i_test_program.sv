
`timescale 1ns/1ps

module rv32i_test_program;

    import rv32i_encoder_pkg::*;

    localparam int MEM_DEPTH = 1024;

    instr_t program_mem [0:MEM_DEPTH-1];

    int fail_fixups[$];

    int pc_index = 0;
    int fail_index;
    int pass_index;

    int checks = 0;

    int jal_index;
    int return_index;
    int subroutine_index;
    int jump_done_index;
    int jump_fixup;

    int loop_index;

    int fd;

    // ==========================================
    // EMIT ONE INSTRUCTION
    // ==========================================

    task automatic emit(input instr_t instruction);

        if (pc_index >= MEM_DEPTH)
            $fatal(1, "Instruction memory overflow");

        program_mem[pc_index] = instruction;

        pc_index++;

    endtask

    // ==========================================
    // BRANCH TO FAILURE HANDLER
    // ==========================================

    task automatic fail_if(input instr_t instruction);

        fail_fixups.push_back(pc_index);

        emit(instruction);

        checks++;

    endtask

    // ==========================================
    // CHECK REGISTER AGAINST IMMEDIATE
    // x30 is reserved as scratch register
    // ==========================================

    task automatic expect_imm(
        input reg_t rd,
        input int expected
    );

        if (expected < -2048 || expected > 2047)
            $fatal(1, "Expected immediate out of range");

        if (rd == 30)
            $fatal(1, "x30 is reserved");

        emit(rv_addi(30, 0, expected));

        fail_if(rv_bne(rd, 30, 0));

    endtask

    // ==========================================
    // CHECK TWO REGISTERS
    // ==========================================

    task automatic expect_equal(
        input reg_t rs1,
        input reg_t rs2
    );

        fail_if(rv_bne(rs1, rs2, 0));

    endtask

    // ==========================================
    // CHECK A TAKEN BRANCH
    // Correct branch skips failure instruction
    // ==========================================

    task automatic expect_taken(
        input instr_t instruction
    );

        emit(instruction);

        fail_if(rv_beq(0, 0, 0));

    endtask

    // ==========================================
    // PATCH BRANCH OFFSETS
    // ==========================================

    task automatic patch_branch(
        input int index,
        input int target
    );

        instr_t old_instr;
        int offset;

        old_instr = program_mem[index];

        offset = (target - index) * 4;

        if (offset < -4096 ||
            offset > 4094 ||
            (offset % 4) != 0)
            $fatal(1, "Invalid branch offset");

        program_mem[index] = encode_b(
            offset[12:0],
            old_instr[24:20],
            old_instr[19:15],
            old_instr[14:12],
            OP_BRANCH
        );

    endtask

    // ==========================================
    // PATCH JUMP OFFSETS
    // ==========================================

    task automatic patch_jump(
        input int index,
        input int target,
        input reg_t rd
    );

        int offset;

        offset = (target - index) * 4;

        if (offset < -1048576 ||
            offset > 1048574 ||
            (offset % 4) != 0)
            $fatal(1, "Invalid jump offset");

        program_mem[index] = rv_jal(rd, offset);

    endtask

    // ==========================================
    // MAIN TEST PROGRAM GENERATION
    // ==========================================

    initial begin

        $display("====================================");
        $display(" RV32I FULL TEST PROGRAM GENERATOR");
        $display("====================================");

        // Initialize unused locations to NOP

        foreach (program_mem[i])
            program_mem[i] = rv_nop();

        emit(rv_addi(31, 0, 0));

        // ======================================
        // TEST 1: R-TYPE INSTRUCTIONS
        // ======================================

        $display("Generating R-type tests");

        emit(rv_addi(1, 0, 10));
        emit(rv_addi(2, 0, 3));
        emit(rv_addi(5, 0, -8));

        // ADD
        emit(rv_add(3, 1, 2));
        expect_imm(3, 13);

        // SUB
        emit(rv_sub(3, 1, 2));
        expect_imm(3, 7);

        // SLL
        emit(rv_sll(3, 1, 2));
        expect_imm(3, 80);

        // SLT
        emit(rv_slt(3, 5, 1));
        expect_imm(3, 1);

        // SLTU
        emit(rv_sltu(3, 5, 1));
        expect_imm(3, 0);

        // XOR
        emit(rv_xor(3, 1, 2));
        expect_imm(3, 9);

        // SRL
        emit(rv_srl(3, 1, 2));
        expect_imm(3, 1);

        // SRA
        emit(rv_sra(3, 5, 2));
        expect_imm(3, -1);

        // OR
        emit(rv_or(3, 1, 2));
        expect_imm(3, 11);

        // AND
        emit(rv_and(3, 1, 2));
        expect_imm(3, 2);

        // ======================================
        // TEST 2: I-TYPE INSTRUCTIONS
        // ======================================

        $display("Generating I-type tests");

        // ADDI
        emit(rv_addi(3, 1, -5));
        expect_imm(3, 5);

        // SLTI
        emit(rv_slti(3, 5, 0));
        expect_imm(3, 1);

        // SLTIU
        emit(rv_sltiu(3, 5, 1));
        expect_imm(3, 0);

        // XORI
        emit(rv_xori(3, 1, 3));
        expect_imm(3, 9);

        // ORI
        emit(rv_ori(3, 1, 3));
        expect_imm(3, 11);

        // ANDI
        emit(rv_andi(3, 1, 3));
        expect_imm(3, 2);

        // SLLI
        emit(rv_slli(3, 1, 3));
        expect_imm(3, 80);

        // SRLI
        emit(rv_srli(3, 1, 1));
        expect_imm(3, 5);

        // SRAI
        emit(rv_srai(3, 5, 1));
        expect_imm(3, -4);

        // ======================================
        // TEST 3: LOAD AND STORE
        // ======================================

        $display("Generating memory tests");

        // Data memory base address = 256

        emit(rv_addi(10, 0, 256));

        // SW and LW

        emit(rv_lui(11, 20'h12345));
        emit(rv_addi(11, 11, 12'h678));

        emit(rv_sw(11, 10, 0));
        emit(rv_lw(12, 10, 0));

        expect_equal(11, 12);

        // SB and LB

        emit(rv_addi(11, 0, -128));
        emit(rv_sb(11, 10, 4));

        emit(rv_lb(12, 10, 4));
        expect_imm(12, -128);

        // LBU

        emit(rv_lbu(12, 10, 4));
        expect_imm(12, 128);

        // SH and LH

        emit(rv_lui(11, 20'hFFFF8));

        emit(rv_sh(11, 10, 6));
        emit(rv_lh(12, 10, 6));

        expect_equal(11, 12);

        // LHU

        emit(rv_lhu(12, 10, 6));
        emit(rv_lui(13, 20'h00008));

        expect_equal(12, 13);

        // Byte lane preservation

        emit(rv_addi(11, 0, 85));
        emit(rv_sb(11, 10, 1));

        emit(rv_lbu(12, 10, 1));
        expect_imm(12, 85);

        emit(rv_lbu(12, 10, 0));
        expect_imm(12, 120);

        emit(rv_lbu(12, 10, 2));
        expect_imm(12, 52);

        emit(rv_lbu(12, 10, 3));
        expect_imm(12, 18);

        // Negative memory offset

        emit(rv_addi(14, 10, 4));
        emit(rv_lw(12, 14, -4));

        emit(rv_lui(13, 20'h12345));
        emit(rv_addi(13, 13, 12'h578));

        expect_equal(12, 13);

        // ======================================
        // TEST 4: BRANCH INSTRUCTIONS
        // ======================================

        $display("Generating branch tests");

        emit(rv_addi(1, 0, 5));
        emit(rv_addi(2, 0, 5));
        emit(rv_addi(3, 0, 10));
        emit(rv_addi(4, 0, -1));

        // BEQ taken and not taken

        expect_taken(rv_beq(1, 2, 8));
        fail_if(rv_beq(1, 3, 0));

        // BNE taken and not taken

        expect_taken(rv_bne(1, 3, 8));
        fail_if(rv_bne(1, 2, 0));

        // BLT taken and not taken

        expect_taken(rv_blt(4, 1, 8));
        fail_if(rv_blt(3, 1, 0));

        // BGE taken and not taken

        expect_taken(rv_bge(3, 1, 8));
        fail_if(rv_bge(4, 1, 0));

        // BLTU taken and not taken

        expect_taken(rv_bltu(1, 4, 8));
        fail_if(rv_bltu(4, 1, 0));

        // BGEU taken and not taken

        expect_taken(rv_bgeu(4, 1, 8));
        fail_if(rv_bgeu(1, 4, 0));

        // Backward branch loop

        emit(rv_addi(6, 0, 3));

        loop_index = pc_index;

        emit(rv_addi(6, 6, -1));

        emit(rv_bne(
            6, 0,
            (loop_index - pc_index) * 4
        ));

        expect_imm(6, 0);

        // ======================================
        // TEST 5: LUI AND AUIPC
        // ======================================

        $display("Generating upper immediate tests");

        // LUI

        emit(rv_lui(3, 20'h12345));

        emit(rv_srli(4, 3, 12));

        emit(rv_lui(5, 20'h00012));
        emit(rv_addi(5, 5, 12'h345));

        expect_equal(4, 5);

        // AUIPC: exact current PC

        emit(rv_auipc(3, 0));

        expect_imm(3, (pc_index - 1) * 4);

        // AUIPC: nonzero upper immediate

        emit(rv_auipc(3, 1));

        emit(rv_lui(4, 1));

        emit(rv_addi(
            4, 4,
            (pc_index - 2) * 4
        ));

        expect_equal(3, 4);

        // ======================================
        // TEST 6: JAL AND JALR
        // ======================================

        $display("Generating jump tests");

        jal_index = pc_index;

        emit(rv_jal(20, 0));

        return_index = pc_index;

        expect_imm(22, 77);

        // Verify JAL link address

        expect_imm(20, return_index * 4);

        // Skip subroutine after return

        jump_fixup = pc_index;

        emit(rv_jal(0, 0));

        // Subroutine

        subroutine_index = pc_index;

        emit(rv_addi(22, 0, 77));

        // Set bit zero to test JALR masking

        emit(rv_ori(23, 20, 1));

        emit(rv_jalr(24, 23, 0));

        jump_done_index = pc_index;

        patch_jump(
            jal_index,
            subroutine_index,
            20
        );

        patch_jump(
            jump_fixup,
            jump_done_index,
            0
        );

        // Verify JALR link address

        expect_imm(24, jump_done_index * 4);

        // ======================================
        // TEST 7: ARITHMETIC BOUNDARIES
        // ======================================

        $display("Generating arithmetic edge cases");

        // Signed overflow

        emit(rv_lui(1, 20'h80000));
        emit(rv_addi(1, 1, -1));

        emit(rv_addi(2, 1, 1));
        emit(rv_lui(3, 20'h80000));

        expect_equal(2, 3);

        // Shift by 31

        emit(rv_addi(1, 0, 1));
        emit(rv_slli(2, 1, 31));

        expect_equal(2, 3);

        emit(rv_srli(2, 2, 31));
        expect_imm(2, 1);

        emit(rv_srai(2, 3, 31));
        expect_imm(2, -1);

        // Shift by zero

        emit(rv_slli(2, 3, 0));
        expect_equal(2, 3);

        // Register shift amount masking

        emit(rv_addi(1, 0, 1));
        emit(rv_addi(2, 0, 32));

        emit(rv_sll(3, 1, 2));
        expect_imm(3, 1);

        // Immediate boundaries

        emit(rv_addi(1, 0, -2048));
        expect_imm(1, -2048);

        emit(rv_addi(1, 0, 2047));
        expect_imm(1, 2047);

        // ======================================
        // TEST 8: x0 AND NOP
        // ======================================

        $display("Generating x0 and NOP tests");

        emit(rv_addi(0, 0, 100));
        emit(rv_add(0, 1, 2));
        emit(rv_lw(0, 10, 0));

        // Copy x0 to another register

        emit(rv_addi(6, 0, 0));

        // Check against a value derived
        // from a known nonzero register

        emit(rv_sub(7, 1, 1));

        expect_equal(6, 7);

        emit(rv_addi(15, 0, 55));

        repeat (8)
            emit(rv_nop());

        expect_imm(15, 55);

        // ======================================
        // TEST 9: REPEATED PAYLOAD
        // ======================================

        $display("Generating data-aware gating tests");

        repeat (16)
            emit(rv_addi(17, 0, 25));

        expect_imm(17, 25);

        repeat (8)
            emit(rv_add(18, 17, 17));

        expect_imm(18, 50);

        repeat (8)
            emit(rv_nop());

        emit(rv_addi(19, 0, 100));

        expect_imm(19, 100);

        // ======================================
        // TEST 10: FORWARDING
        // ======================================

        $display("Generating forwarding tests");

        emit(rv_addi(1, 0, 10));
        emit(rv_addi(2, 1, 20));

        emit(rv_add(3, 2, 1));
        emit(rv_add(4, 3, 2));

        expect_imm(4, 70);

        // Store-load-use dependency

        emit(rv_sw(4, 10, 16));

        emit(rv_lw(6, 10, 16));
        emit(rv_addi(7, 6, 1));

        expect_imm(7, 71);

        // ======================================
        // TEST 11: WRONG-PATH STORE
        // ======================================

        $display("Generating pipeline flush tests");

        emit(rv_sw(0, 10, 20));

        emit(rv_beq(0, 0, 8));

        // This store must be flushed

        emit(rv_sw(4, 10, 20));

        emit(rv_lw(6, 10, 20));

        expect_imm(6, 0);

        // Wrong-path register write

        emit(rv_addi(25, 0, 11));

        emit(rv_jal(0, 8));

        // This instruction must be flushed

        emit(rv_addi(25, 0, 99));

        expect_imm(25, 11);

        // ======================================
        // SUCCESS HANDLER
        // ======================================

        pass_index = pc_index;

        emit(rv_addi(31, 0, 1));

        emit(rv_jal(0, 0));

        // ======================================
        // FAILURE HANDLER
        // ======================================

        fail_index = pc_index;

        emit(rv_addi(31, 0, -1));

        emit(rv_jal(0, 0));

        // ======================================
        // PATCH ALL FAILURE BRANCHES
        // ======================================

        foreach (fail_fixups[i])
            patch_branch(
                fail_fixups[i],
                fail_index
            );

        // ======================================
        // GENERATE HEX FILE
        // ======================================

        $writememh(
            "../programs/hex/rv32i_full_test.hex",
            program_mem
        );

        // Confirm output file is accessible

        fd = $fopen(
            "../programs/hex/rv32i_full_test.hex",
            "r"
        );

        if (fd == 0)
            $fatal(1, "HEX file generation failed");

        $fclose(fd);

        // ======================================
        // GENERATION REPORT
        // ======================================

        $display("====================================");
        $display(" TEST PROGRAM GENERATION SUMMARY");
        $display("====================================");

        $display(
            "Program instructions : %0d",
            pc_index
        );

        $display(
            "Program size         : %0d bytes",
            pc_index * 4
        );

        $display(
            "Self-check scenarios : %0d",
            checks
        );

        $display(
            "Patched branches     : %0d",
            fail_fixups.size()
        );

        $display(
            "Success PC           : %08h",
            pass_index * 4
        );

        $display(
            "Failure PC           : %08h",
            fail_index * 4
        );

        $display(
            "Memory utilization   : %0.2f%%",
            100.0 * pc_index / MEM_DEPTH
        );

        $display(
            "Output: rv32i_full_test.hex"
        );

        $display("====================================");

        $display("TEST PROGRAM GENERATION PASSED");

        $finish;

    end

endmodule

