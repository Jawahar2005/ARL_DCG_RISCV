
`timescale 1ns/1ps

module rv32i_fault_program_generator;

    import rv32i_encoder_pkg::*;

    logic [31:0] program_mem [0:1023];

    string filename;

    // Initialize every unused location to NOP.

    task automatic initialize_program();

        foreach (program_mem[i])
            program_mem[i] = rv_nop();

        // Establish known architectural state.

        program_mem[0] = rv_addi(5'd1, 5'd0, 100);
        program_mem[1] = rv_addi(5'd2, 5'd0, 85);
        program_mem[2] = rv_sw(5'd2, 5'd0, 0);

        // Faulting instruction at PC = 12.

        program_mem[3] = rv_nop();

        // These instructions must not execute
        // after an accepted fault.

        program_mem[4] = rv_addi(5'd1, 5'd0, 999);
        program_mem[5] = rv_sw(5'd1, 5'd0, 0);

        program_mem[6] = rv_addi(5'd31, 5'd0, 1);

        program_mem[7] = rv_jal(5'd0, 0);

    endtask

    task automatic save_program(input int test_id);

        filename = $sformatf(
            "../programs/hex/fault_tests/fault_%02d.hex",
            test_id
        );

        $writememh(filename, program_mem);

        $display("Generated: %s", filename);

    endtask

    initial begin

        // F01: Illegal opcode.

        initialize_program();

        program_mem[3] = 32'hFFFFFFFF;

        save_program(1);

        // F02: Illegal R-type funct7.

        initialize_program();

        program_mem[3] = 32'hFE2081B3;

        save_program(2);

        // F03: Illegal SLLI encoding.

        initialize_program();

        program_mem[3] = 32'h40109193;

        save_program(3);

        // F04: Misaligned halfword load.

        initialize_program();

        program_mem[3] = rv_lh(5'd1, 5'd0, 1);

        save_program(4);

        // F05: Misaligned word load.

        initialize_program();

        program_mem[3] = rv_lw(5'd1, 5'd0, 2);

        save_program(5);

        // F06: Misaligned halfword store.

        initialize_program();

        program_mem[3] = rv_sh(5'd1, 5'd0, 1);

        save_program(6);

        // F07: Misaligned word store.

        initialize_program();

        program_mem[3] = rv_sw(5'd1, 5'd0, 2);

        save_program(7);

        // F08: Out-of-range load.
        // Data memory size = 4096 bytes.

        initialize_program();

        program_mem[0] = rv_lui(5'd1, 20'h00001);

        program_mem[3] = rv_lw(5'd1, 5'd1, 0);

        save_program(8);

        // F09: Out-of-range store.

        initialize_program();

        program_mem[0] = rv_lui(5'd1, 20'h00001);

        program_mem[3] = rv_sw(5'd2, 5'd1, 0);

        save_program(9);

        // F10: Taken branch to misaligned target.

        initialize_program();

        program_mem[3] = rv_beq(5'd0, 5'd0, 2);

        save_program(10);

        // F11: JAL to misaligned target.

        initialize_program();

        program_mem[3] = rv_jal(5'd1, 2);

        save_program(11);

        // F12: JALR to misaligned target.
        // Bit zero clearing does not fix bit one.

        initialize_program();

        program_mem[3] = rv_jalr(5'd1, 5'd0, 2);

        save_program(12);

        // F13: Wrong-path illegal instruction.

        initialize_program();

        program_mem[3] = rv_beq(5'd0, 5'd0, 12);

        program_mem[4] = 32'hFFFFFFFF;

        program_mem[5] = rv_sw(5'd1, 5'd0, 0);

        save_program(13);

        // F14: Wrong-path misaligned store.

        initialize_program();

        program_mem[3] = rv_jal(5'd0, 12);

        program_mem[4] = rv_sw(5'd1, 5'd0, 2);

        program_mem[5] = rv_sw(5'd1, 5'd0, 0);

        save_program(14);

        // F15: Non-taken branch with
        // a misaligned potential target.

        initialize_program();

        program_mem[3] = rv_bne(5'd0, 5'd0, 2);

        program_mem[4] = rv_nop();

        program_mem[5] = rv_nop();

        save_program(15);

        $display("====================================");
        $display("15 FAULT TEST PROGRAMS GENERATED");
        $display("====================================");

        $finish;

    end

endmodule

