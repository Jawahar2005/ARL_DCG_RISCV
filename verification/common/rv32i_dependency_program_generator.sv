`timescale 1ns/1ps

module rv32i_dependency_program_generator;

    import rv32i_encoder_pkg::*;

    localparam int IMEM_DEPTH = 1024;

    localparam int ITERATIONS = 30;

    logic [31:0] program_mem [0:IMEM_DEPTH-1];

    int index = 0;

    int completion_pc;

    int expected_retirements;

    int expected_final_pc;

    int fd;


    // =====================================
    // Instruction emission
    // =====================================

    task automatic emit(
        input logic [31:0] instruction
    );

        if (index >= IMEM_DEPTH)

            $fatal(
                1,
                "Instruction memory overflow"
            );

        program_mem[index] = instruction;

        index++;

    endtask


    // =====================================
    // Dependency stress block
    // =====================================

    task automatic emit_dependency_block(
        input int iteration
    );

        // 1. Consecutive RAW dependencies

        emit(rv_addi(1, 0, iteration));

        emit(rv_add(2, 1, 1));

        emit(rv_add(3, 2, 1));

        emit(rv_add(4, 3, 2));


        // 2. Dual-source dependencies

        emit(rv_add(5, 4, 4));

        emit(rv_sub(6, 5, 4));


        // 3. WAW dependencies

        emit(rv_addi(7, 6, 1));

        emit(rv_addi(7, 7, 2));

        emit(rv_addi(7, 7, 3));


        // 4. WAR dependencies

        emit(rv_add(8, 7, 6));

        emit(rv_addi(7, 0, iteration));


        // 5. ALU-to-store dependency

        emit(rv_addi(9, 8, 1));

        emit(rv_sw(9, 28, 0));


        // 6. Load-use dependency

        emit(rv_lw(10, 28, 0));

        emit(rv_add(11, 10, 9));


        // 7. Load-to-store dependency

        emit(rv_lw(12, 28, 0));

        emit(rv_sw(12, 28, 4));


        // 8. ALU-to-load address dependency

        emit(rv_addi(13, 28, 4));

        emit(rv_lw(14, 13, 0));


        // 9. ALU-to-branch dependency
        // Branch must be taken.

        emit(rv_addi(15, 14, 0));

        emit(rv_beq(15, 14, 8));

        // Must be skipped.

        emit(rv_addi(29, 29, 1));


        // 10. Load-to-branch dependency

        emit(rv_lw(16, 28, 4));

        emit(rv_beq(16, 14, 8));

        // Must be skipped.

        emit(rv_addi(29, 29, 1));


        // 11. Repeated values

        emit(rv_addi(17, 16, 0));

        emit(rv_addi(17, 17, 0));


        // 12. Zero-register protection

        emit(rv_addi(0, 17, 100));

        emit(rv_add(18, 0, 17));


        // 13. Forwarded store address/data

        emit(rv_addi(19, 28, 8));

        emit(rv_addi(20, 18, 1));

        emit(rv_sw(20, 19, 0));

        emit(rv_lw(21, 19, 0));

    endtask


    // =====================================
    // Main generator
    // =====================================

    initial begin

        // Initialize unused memory with NOPs.

        for (int i = 0; i < IMEM_DEPTH; i++)

            program_mem[i] = rv_nop();


        // Phase A: initialization

        emit(rv_addi(28, 0, 512));

        emit(rv_addi(29, 0, 0));

        emit(rv_addi(31, 0, 0));


        // Phase B: dependency stress

        for (int i = 1;
             i <= ITERATIONS;
             i++)

            emit_dependency_block(i);


        // Phase C: self-checking completion

        // x29 must remain zero.
        // Nonzero means a wrong-path instruction
        // executed after a taken branch.

        emit(rv_bne(29, 0, 12));


        // Success marker.

        completion_pc = index * 4;

        emit(rv_addi(31, 0, 1));


        // Success loop.

        emit(rv_jal(0, 0));


        // Failure marker.

        emit(rv_addi(31, 0, -1));


        // Failure loop.

        emit(rv_jal(0, 0));


        expected_retirements =
            3 + ITERATIONS * 31 + 2;

        expected_final_pc =
            completion_pc + 4;


        // =================================
        // Generator consistency checks
        // =================================

        if (index != 998)

            $fatal(
                1,
                "Incorrect instruction count=%0d",
                index
            );


        $writememh(
            "../programs/hex/rv32i_dependency_test.hex",
            program_mem
        );


        fd = $fopen(
            "../reports/uvm/results/rv32i_dependency_program.csv",
            "w"
        );

        if (fd == 0)

            $fatal(
                1,
                "Cannot create metadata CSV"
            );


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Iterations,%0d",
            ITERATIONS);

        $fdisplay(fd, "Program_Instructions,%0d",
            index);

        $fdisplay(fd, "Expected_Retirements,%0d",
            expected_retirements);

        $fdisplay(fd, "Completion_PC,%0d",
            completion_pc);

        $fdisplay(fd, "Completion_PC_Hex,%08h",
            completion_pc);

        $fdisplay(fd, "Expected_Final_PC,%0d",
            expected_final_pc);

        $fdisplay(fd, "IMEM_Depth,%0d",
            IMEM_DEPTH);

        $fclose(fd);


        $display(
            "DEPENDENCY PROGRAM GENERATION PASSED"
        );

        $finish;

    end

endmodule
