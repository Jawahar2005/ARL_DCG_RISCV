`timescale 1ns/1ps

module rv32i_memory_program_generator;

    import rv32i_encoder_pkg::*;

    localparam int IMEM_DEPTH = 1024;

    logic [31:0] program_mem [0:IMEM_DEPTH-1];

    int unsigned index = 0;

    int unsigned completion_pc;

    int unsigned expected_retirements;

    int fd;


    task automatic emit(
        input logic [31:0] instruction
    );

        if (index >= IMEM_DEPTH)
            $fatal(1, "Instruction memory overflow");

        program_mem[index] = instruction;

        index++;

    endtask


    initial begin

        for (int i = 0; i < IMEM_DEPTH; i++)
            program_mem[i] = rv_nop();


        // =====================================
        // PHASE A: Initialize memory
        // =====================================

        // x1 = base address 256

        emit(rv_addi(5'd1, 5'd0, 256));

        // x2 = 0x80FF7F01

        emit(rv_lui(5'd2, 20'h80FF8));

        emit(rv_addi(5'd2, 5'd2, -255));

        // Store initial word.

        emit(rv_sw(5'd2, 5'd1, 0));


        // =====================================
        // PHASE B: Signed byte loads
        // =====================================

        for (int lane = 0; lane < 4; lane++)

            emit(rv_lb(
                5'd3 + lane,
                5'd1,
                lane
            ));


        // =====================================
        // PHASE C: Unsigned byte loads
        // =====================================

        for (int lane = 0; lane < 4; lane++)

            emit(rv_lbu(
                5'd7 + lane,
                5'd1,
                lane
            ));


        // =====================================
        // PHASE D: Halfword loads
        // =====================================

        emit(rv_lh(5'd11, 5'd1, 0));

        emit(rv_lh(5'd12, 5'd1, 2));

        emit(rv_lhu(5'd13, 5'd1, 0));

        emit(rv_lhu(5'd14, 5'd1, 2));


        // =====================================
        // PHASE E: Word load
        // =====================================

        emit(rv_lw(5'd15, 5'd1, 0));


        // =====================================
        // PHASE F: Byte stores and readback
        // =====================================

        // x16 = 0xA5

        emit(rv_addi(5'd16, 5'd0, 165));


        for (int lane = 0; lane < 4; lane++) begin

            emit(rv_sb(
                5'd16,
                5'd1,
                lane
            ));

            emit(rv_lbu(
                5'd17 + lane,
                5'd1,
                lane
            ));

            // Read complete word to verify
            // preservation of other byte lanes.

            emit(rv_lw(
                5'd21,
                5'd1,
                0
            ));

        end


        // =====================================
        // PHASE G: Halfword stores
        // =====================================

        // x22 = 0x00001234

        emit(rv_lui(5'd22, 20'h00001));

        emit(rv_addi(5'd22, 5'd22, 564));


        // Lower halfword.

        emit(rv_sh(5'd22, 5'd1, 0));

        emit(rv_lhu(5'd23, 5'd1, 0));

        emit(rv_lw(5'd24, 5'd1, 0));


        // Upper halfword.

        emit(rv_sh(5'd22, 5'd1, 2));

        emit(rv_lhu(5'd25, 5'd1, 2));

        emit(rv_lw(5'd26, 5'd1, 0));


        // =====================================
        // PHASE H: Memory dependencies
        // =====================================

        // Store x26 = 0x12341234
        // to the next aligned word.

        emit(rv_sw(5'd26, 5'd1, 4));

        // Immediate store-to-load dependency.

        emit(rv_lw(5'd27, 5'd1, 4));

        // Immediate load-to-ALU dependency.

        emit(rv_addi(5'd28, 5'd27, 1));

        // Immediate ALU-to-store dependency.

        emit(rv_sw(5'd28, 5'd1, 8));

        // Read back stored result.

        emit(rv_lw(5'd29, 5'd1, 8));


        // =====================================
        // PHASE I: Negative address offset
        // =====================================

        // x30 = base address + 16

        emit(rv_addi(5'd30, 5'd1, 16));

        // Read address 256 using offset -16.

        emit(rv_lw(5'd30, 5'd30, -16));


        // =====================================
        // PHASE J: Completion marker
        // =====================================

        completion_pc = index * 4;

        emit(rv_addi(5'd31, 5'd0, 1));

        expected_retirements = index;

        emit(rv_jal(5'd0, 0));


        // =====================================
        // Validate program structure
        // =====================================

        if (expected_retirements != 46)
            $fatal(1, "Incorrect retirement count");

        if (completion_pc != 180)
            $fatal(1, "Incorrect completion PC");

        if (index != 47)
            $fatal(1, "Incorrect program length");


        // =====================================
        // Write HEX file
        // =====================================

        fd = $fopen(
            "../programs/hex/rv32i_memory_test.hex",
            "w"
        );

        if (fd == 0)
            $fatal(1, "Cannot create memory HEX file");

        for (int i = 0; i < IMEM_DEPTH; i++)
            $fdisplay(fd, "%08h", program_mem[i]);

        $fclose(fd);


        // =====================================
        // Write metadata
        // =====================================

        fd = $fopen(
            "../reports/uvm/results/rv32i_memory_program.csv",
            "w"
        );

        if (fd == 0)
            $fatal(1, "Cannot create metadata");

        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Program_Instructions,%0d",
            index);

        $fdisplay(fd, "Expected_Retirements,%0d",
            expected_retirements);

        $fdisplay(fd, "Completion_PC,%0d",
            completion_pc);

        $fdisplay(fd, "Completion_PC_Hex,%08h",
            completion_pc);

        $fdisplay(fd, "Expected_Final_PC,%0d",
            completion_pc + 4);

        $fdisplay(fd, "Target_Memory_Instructions,8");

        $fdisplay(fd, "Target_Memory_Masks,7");

        $fdisplay(fd, "Target_Legal_Cross_Bins,20");

        $fdisplay(fd, "IMEM_Depth,%0d",
            IMEM_DEPTH);

        $fclose(fd);


        $display("====================================");

        $display(" MEMORY STRESS PROGRAM GENERATED");

        $display("====================================");

        $display("Program instructions : %0d",
            index);

        $display("Expected retirements : %0d",
            expected_retirements);

        $display("Completion PC        : %0d",
            completion_pc);

        $display("Completion PC hex    : %08h",
            completion_pc);

        $display("Memory instructions  : 8");

        $display("Legal masks          : 7");

        $display("Legal cross bins     : 20");

        $display("MEMORY PROGRAM GENERATION PASSED");

        $finish;

    end

endmodule
