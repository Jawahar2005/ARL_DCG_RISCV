`timescale 1ns/1ps

module rv32i_random_program_generator;

    import rv32i_encoder_pkg::*;

    import rv32i_random_instruction_pkg::*;


    localparam int IMEM_DEPTH = 1024;

    logic [31:0] program_mem[0:IMEM_DEPTH-1];

    rv32i_random_instruction item;

    int unsigned index = 0;

    int unsigned seed = 2026;

    int unsigned random_blocks = 200;

    int unsigned completion_pc;

    int unsigned instruction_hits[37];

    int unsigned unique_kinds;

    int fd;

    string hex_file;

    string csv_file;


    // =========================================
    // Emit instruction
    // =========================================

    task automatic emit(
        input logic [31:0] instruction
    );

        if (index >= IMEM_DEPTH)

            $fatal(1, "Instruction memory overflow");

        program_mem[index] = instruction;

        index++;

    endtask


    // =========================================
    // Emit one controlled random block
    // =========================================

    task automatic emit_random_block();

        instruction_hits[int'(item.kind)]++;


        case (item.kind)

            RAND_BEQ,
            RAND_BNE,
            RAND_BLT,
            RAND_BGE,
            RAND_BLTU,
            RAND_BGEU: begin

                // Branch to PC + 8.

                emit(item.encode());

                // Executed only if branch not taken.

                emit(rv_addi(
                    item.rd,
                    item.rs1,
                    item.imm
                ));

            end


            RAND_JAL: begin

                emit(item.encode());

                // Always skipped.

                emit(rv_addi(
                    item.rd,
                    item.rs1,
                    item.imm
                ));

            end


            RAND_JALR: begin

                // x30 = current PC.

                emit(rv_auipc(
                    5'd30,
                    20'h00000
                ));

                // x30 = block start + 16.

                emit(rv_addi(
                    5'd30,
                    5'd30,
                    16
                ));

                // Jump to next block.

                emit(item.encode());

                // Always skipped.

                emit(rv_addi(
                    item.rd,
                    item.rs1,
                    item.imm
                ));

            end


            default: begin

                emit(item.encode());

            end

        endcase

    endtask


    initial begin

        // =====================================
        // Runtime configuration
        // =====================================

        if ($value$plusargs("SEED=%d", seed))

            $display("Requested seed: %0d", seed);


        if ($value$plusargs(
            "BLOCKS=%d",
            random_blocks
        ))

            $display(
                "Requested blocks: %0d",
                random_blocks
            );


        // Worst-case block size is 4 instructions.
        // Reserve space for initialization,
        // directed instruction prefix and marker.

        if (random_blocks < 1 ||
            random_blocks > 230)

            $fatal(
                1,
                "BLOCKS must be between 1 and 230"
            );


        hex_file = $sformatf(
            "../programs/hex/rv32i_random_%0d.hex",
            seed
        );

        csv_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d.csv",
            seed
        );


        item = new();

        item.srandom(seed);


        for (int i = 0; i < IMEM_DEPTH; i++)

            program_mem[i] = rv_nop();


        // =====================================
        // Initialize general-purpose registers
        // =====================================

        for (int r = 1; r <= 27; r++)

            emit(rv_addi(
                r[4:0],
                5'd0,
                r * 17
            ));


        // Reserved memory base.

        emit(rv_addi(
            5'd28,
            5'd0,
            1024
        ));


        // Reserved comparison constant.

        emit(rv_addi(
            5'd29,
            5'd0,
            1
        ));


        // Reserved jump address.

        emit(rv_addi(
            5'd30,
            5'd0,
            0
        ));


        // Completion register starts at zero.

        emit(rv_addi(
            5'd31,
            5'd0,
            0
        ));


        // =====================================
        // Initialize selected memory words
        // =====================================

        for (int r = 1; r <= 16; r++)

            emit(rv_sw(
                r[4:0],
                5'd28,
                (r-1)*4
            ));


        // =====================================
        // Coverage-directed prefix
        // Generate each instruction kind once.
        // =====================================

        for (int k = 0; k < 37; k++) begin

            if (!item.randomize() with {
                kind == random_instr_kind_e'(k);
            })

                $fatal(
                    1,
                    "Directed randomization failed"
                );

            emit_random_block();

        end


        // =====================================
        // Weighted constrained-random blocks
        // =====================================

        repeat (random_blocks) begin

            if (!item.randomize())

                $fatal(
                    1,
                    "Random instruction generation failed"
                );

            emit_random_block();

        end


        // =====================================
        // Completion marker
        // =====================================

        completion_pc = index * 4;

        emit(rv_addi(
            5'd31,
            5'd0,
            1
        ));

        emit(rv_jal(
            5'd0,
            0
        ));


        // =====================================
        // Validate generation coverage
        // =====================================

        unique_kinds = 0;

        for (int k = 0; k < 37; k++)

            if (instruction_hits[k] > 0)

                unique_kinds++;


        if (unique_kinds != 37)

            $fatal(
                1,
                "Instruction generation coverage incomplete"
            );


        // =====================================
        // Write program HEX
        // =====================================

        fd = $fopen(hex_file, "w");

        if (fd == 0)

            $fatal(1, "Cannot create random HEX");


        for (int i = 0; i < IMEM_DEPTH; i++)

            $fdisplay(
                fd,
                "%08h",
                program_mem[i]
            );

        $fclose(fd);


        // =====================================
        // Write generation metadata
        // =====================================

        fd = $fopen(csv_file, "w");

        if (fd == 0)

            $fatal(1, "Cannot create metadata CSV");


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Seed,%0d", seed);

        $fdisplay(fd, "Random_Blocks,%0d",
            random_blocks);

        $fdisplay(fd, "Directed_Blocks,37");

        $fdisplay(fd, "Total_Blocks,%0d",
            random_blocks + 37);

        $fdisplay(fd, "Program_Instructions,%0d",
            index);

        $fdisplay(fd, "Completion_PC,%0d",
            completion_pc);

        $fdisplay(fd, "Completion_PC_Hex,%08h",
            completion_pc);

        $fdisplay(fd, "Expected_Final_PC,%0d",
            completion_pc + 4);

        $fdisplay(fd, "Generated_Instruction_Kinds,%0d",
            unique_kinds);

        $fdisplay(fd, "IMEM_Depth,%0d",
            IMEM_DEPTH);


        for (int k = 0; k < 37; k++) begin

            random_instr_kind_e kind;

            kind = random_instr_kind_e'(k);

            $fdisplay(
                fd,
                "%s,%0d",
                kind.name(),
                instruction_hits[k]
            );

        end


        $fclose(fd);


        // =====================================
        // Final report
        // =====================================

        $display("====================================");

        $display(" RANDOM PROGRAM GENERATION RESULTS");

        $display("====================================");

        $display("Seed                 : %0d",
            seed);

        $display("Random blocks        : %0d",
            random_blocks);

        $display("Directed blocks      : 37");

        $display("Program instructions : %0d",
            index);

        $display("Completion PC        : %08h",
            completion_pc);

        $display("Instruction kinds    : %0d/37",
            unique_kinds);

        $display("HEX file             : %s",
            hex_file);

        $display("Metadata file        : %s",
            csv_file);

        $display(
            "RANDOM PROGRAM GENERATION PASSED"
        );

        $finish;

    end

endmodule
