`timescale 1ns/1ps

module rv32i_register_program_generator;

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

        // Initialize unused locations with NOP.

        for (int i = 0; i < IMEM_DEPTH; i++)
            program_mem[i] = rv_nop();


        // =====================================
        // PHASE A: Positive register values
        // =====================================

        for (int r = 0; r < 32; r++) begin

            emit(
                rv_addi(
                    r[4:0],
                    5'd0,
                    r + 100
                )
            );

        end


        // =====================================
        // PHASE B: Register readback
        // =====================================

        for (int r = 0; r < 32; r++) begin

            emit(
                rv_add(
                    r[4:0],
                    r[4:0],
                    5'd0
                )
            );

        end


        // =====================================
        // PHASE C: Negative register values
        // =====================================

        for (int r = 0; r < 32; r++) begin

            emit(
                rv_addi(
                    r[4:0],
                    5'd0,
                    -(r + 100)
                )
            );

        end


        // =====================================
        // PHASE D: Dependent arithmetic
        // =====================================

        for (int r = 1; r < 32; r++) begin

            emit(
                rv_addi(
                    r[4:0],
                    r[4:0],
                    1
                )
            );

            emit(
                rv_add(
                    r[4:0],
                    r[4:0],
                    r[4:0]
                )
            );

        end


        // =====================================
        // PHASE E: x0 verification
        // =====================================

        // Attempt to modify x0.

        emit(
            rv_addi(
                5'd0,
                5'd0,
                999
            )
        );


        // Copy x0 into x30.

        emit(
            rv_addi(
                5'd30,
                5'd0,
                0
            )
        );


        // If x30 is not zero, jump to failure.
        // Failure marker is 12 bytes ahead.

        emit(
            rv_bne(
                5'd30,
                5'd0,
                12
            )
        );


        // Successful completion marker.

        completion_pc = index * 4;

        emit(
            rv_addi(
                5'd31,
                5'd0,
                1
            )
        );


        expected_retirements = index;


        // Successful terminal loop.

        emit(
            rv_jal(
                5'd0,
                0
            )
        );


        // Failure marker.

        emit(
            rv_addi(
                5'd31,
                5'd0,
                -1
            )
        );


        // Failure terminal loop.

        emit(
            rv_jal(
                5'd0,
                0
            )
        );


        // =====================================
        // Generate HEX file
        // =====================================

        fd = $fopen(
            "../programs/hex/rv32i_register_test.hex",
            "w"
        );

        if (fd == 0)
            $fatal(1, "Cannot create register HEX file");


        for (int i = 0; i < IMEM_DEPTH; i++)
            $fdisplay(fd, "%08h", program_mem[i]);

        $fclose(fd);


        // =====================================
        // Generate program metadata
        // =====================================

        fd = $fopen(
            "../reports/uvm/results/rv32i_register_program.csv",
            "w"
        );

        if (fd == 0)
            $fatal(1, "Cannot create program metadata");


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Program_Instructions,%0d",
            index);

        $fdisplay(fd, "Expected_Retirements,%0d",
            expected_retirements);

        $fdisplay(fd, "Completion_PC,%0d",
            completion_pc);

        $fdisplay(fd, "Completion_PC_Hex,%08h",
            completion_pc);

        $fdisplay(fd, "Target_Register_Bins,32");

        $fdisplay(fd, "IMEM_Depth,%0d",
            IMEM_DEPTH);

        $fclose(fd);


        // =====================================
        // Generator self-checks
        // =====================================

        if (expected_retirements != 162)
            $fatal(1, "Unexpected retirement count");

        if (completion_pc != 644)
            $fatal(1, "Unexpected completion PC");

        if (index != 165)
            $fatal(1, "Unexpected program length");


        $display("====================================");
        $display(" REGISTER STRESS PROGRAM GENERATED");
        $display("====================================");

        $display("Program instructions : %0d",
            index);

        $display("Expected retirements : %0d",
            expected_retirements);

        $display("Completion PC        : %0d",
            completion_pc);

        $display("Completion PC hex    : %08h",
            completion_pc);

        $display("Target register bins : 32");

        $display("IMEM depth           : %0d",
            IMEM_DEPTH);

        $display("REGISTER PROGRAM GENERATION PASSED");

        $finish;

    end

endmodule
