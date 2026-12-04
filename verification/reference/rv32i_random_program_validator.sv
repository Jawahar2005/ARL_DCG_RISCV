`timescale 1ns/1ps

module rv32i_random_program_validator;

    import rv32i_reference_pkg::*;

    import rv32i_random_instruction_pkg::*;


    localparam int MAX_RETIREMENTS = 1024;

    localparam int IMEM_DEPTH = 1024;

    localparam int DMEM_BYTES = 4096;


    rv32i_reference_model model;

    rv32i_retire_t packet;


    int unsigned seed = 2026;

    int unsigned completion_pc;

    int unsigned expected_final_pc;

    int unsigned program_instructions;

    int unsigned retired = 0;

    int unsigned instruction_hits[37];

    int unsigned branch_taken = 0;

    int unsigned branch_not_taken = 0;

    int unsigned load_count = 0;

    int unsigned store_count = 0;

    int unsigned jump_count = 0;

    int unsigned unique_instructions = 0;

    int unsigned passed = 0;

    int unsigned failed = 0;


    bit completed = 0;

    bit found_completion_pc = 0;

    bit found_program_length = 0;


    string hex_file;

    string metadata_file;

    string result_file;

    string trace_file;

    string register_file;

    string memory_file;


    int fd;

    int trace_fd;

    int status;

    int parsed_value;

    string line;


    // =========================================
    // Verification helper
    // =========================================

    task automatic check_result(
        input logic condition,
        input string message
    );

        if (condition === 1'b1) begin

            passed++;

        end

        else begin

            failed++;

            $error("CHECK FAILED: %s", message);

        end

    endtask


    // =========================================
    // Independent instruction classification
    // =========================================

    function int decode_kind(
        input logic [31:0] instr
    );

        case (instr[6:0])

            7'b0110011: begin

                case ({instr[31:25], instr[14:12]})

                    10'b0000000_000: return RAND_ADD;
                    10'b0100000_000: return RAND_SUB;
                    10'b0000000_001: return RAND_SLL;
                    10'b0000000_010: return RAND_SLT;
                    10'b0000000_011: return RAND_SLTU;
                    10'b0000000_100: return RAND_XOR;
                    10'b0000000_101: return RAND_SRL;
                    10'b0100000_101: return RAND_SRA;
                    10'b0000000_110: return RAND_OR;
                    10'b0000000_111: return RAND_AND;

                    default: return -1;

                endcase

            end


            7'b0010011: begin

                case (instr[14:12])

                    3'b000: return RAND_ADDI;
                    3'b010: return RAND_SLTI;
                    3'b011: return RAND_SLTIU;
                    3'b100: return RAND_XORI;
                    3'b110: return RAND_ORI;
                    3'b111: return RAND_ANDI;

                    3'b001: begin

                        if (instr[31:25] == 7'b0000000)
                            return RAND_SLLI;

                        return -1;

                    end

                    3'b101: begin

                        if (instr[31:25] == 7'b0000000)
                            return RAND_SRLI;

                        if (instr[31:25] == 7'b0100000)
                            return RAND_SRAI;

                        return -1;

                    end

                    default: return -1;

                endcase

            end


            7'b0000011: begin

                case (instr[14:12])

                    3'b000: return RAND_LB;
                    3'b001: return RAND_LH;
                    3'b010: return RAND_LW;
                    3'b100: return RAND_LBU;
                    3'b101: return RAND_LHU;

                    default: return -1;

                endcase

            end


            7'b0100011: begin

                case (instr[14:12])

                    3'b000: return RAND_SB;
                    3'b001: return RAND_SH;
                    3'b010: return RAND_SW;

                    default: return -1;

                endcase

            end


            7'b1100011: begin

                case (instr[14:12])

                    3'b000: return RAND_BEQ;
                    3'b001: return RAND_BNE;
                    3'b100: return RAND_BLT;
                    3'b101: return RAND_BGE;
                    3'b110: return RAND_BLTU;
                    3'b111: return RAND_BGEU;

                    default: return -1;

                endcase

            end


            7'b0110111: return RAND_LUI;

            7'b0010111: return RAND_AUIPC;

            7'b1101111: return RAND_JAL;

            7'b1100111: begin

                if (instr[14:12] == 3'b000)
                    return RAND_JALR;

                return -1;

            end


            default: return -1;

        endcase

    endfunction


    // =========================================
    // Read generator metadata
    // =========================================

    task automatic read_metadata();

        fd = $fopen(metadata_file, "r");

        if (fd == 0)

            $fatal(
                1,
                "Cannot open metadata: %s",
                metadata_file
            );


        while (!$feof(fd)) begin

            status = $fgets(line, fd);

            if (status != 0) begin

                if ($sscanf(
                    line,
                    "Completion_PC,%d",
                    parsed_value
                ) == 1) begin

                    completion_pc = parsed_value;

                    found_completion_pc = 1;

                end


                if ($sscanf(
                    line,
                    "Program_Instructions,%d",
                    parsed_value
                ) == 1) begin

                    program_instructions = parsed_value;

                    found_program_length = 1;

                end

            end

        end


        $fclose(fd);


        check_result(
            found_completion_pc,
            "Completion PC metadata missing"
        );

        check_result(
            found_program_length,
            "Program length metadata missing"
        );

        check_result(
            completion_pc[1:0] == 2'b00,
            "Completion PC not aligned"
        );

        check_result(
            program_instructions >= 2 &&
            program_instructions <= IMEM_DEPTH,
            "Program length outside IMEM"
        );

        check_result(
            completion_pc ==
                (program_instructions-2)*4,
            "Completion PC inconsistent with program"
        );


        expected_final_pc = completion_pc + 4;


        if (failed != 0)

            $fatal(1, "Invalid generator metadata");

    endtask


    // =========================================
    // Execute and validate one instruction
    // =========================================

    task automatic execute_instruction();

        int kind;

        logic [31:0] previous_pc;


        previous_pc = model.pc;

        packet = model.step();


        if (model.faulted)

            $fatal(
                1,
                "Reference fault PC=%08h Reason=%s",
                previous_pc,
                model.fault_reason
            );


        kind = decode_kind(packet.instr);


        // Eight checks per retired instruction.

        check_result(
            packet.valid === 1'b1,
            "Invalid retirement packet"
        );

        check_result(
            !$isunknown(packet),
            "Unknown retirement fields"
        );

        check_result(
            packet.order == retired,
            "Retirement order mismatch"
        );

        check_result(
            packet.pc == previous_pc,
            "Retirement PC mismatch"
        );

        check_result(
            packet.next_pc == model.pc,
            "Next PC mismatch"
        );

        check_result(
            kind >= 0 && kind < 37,
            "Unsupported instruction"
        );

        check_result(
            packet.next_pc[1:0] == 2'b00 &&
            packet.next_pc > packet.pc &&
            packet.next_pc <= expected_final_pc,
            "Unexpected control-flow target"
        );

        check_result(
            model.read_reg(5'd0) === 32'd0,
            "Architectural zero register modified"
        );


        if (failed != 0)

            $fatal(
                1,
                "Reference validation failed PC=%08h",
                previous_pc
            );


        instruction_hits[kind]++;


        if (kind >= RAND_BEQ &&
            kind <= RAND_BGEU) begin

            if (packet.next_pc != packet.pc + 4)
                branch_taken++;
            else
                branch_not_taken++;

        end


        if (kind == RAND_JAL ||
            kind == RAND_JALR)

            jump_count++;


        if (packet.mem_read)
            load_count++;


        if (packet.mem_write)
            store_count++;


        // Save all 15 architectural fields.

        $fdisplay(
            trace_fd,
            "%0d,%0d,%08h,%08h,%08h,%0d,%0d,%08h,%0d,%0d,%08h,%08h,%08h,%04b,%04b",
            packet.valid,
            packet.order,
            packet.pc,
            packet.instr,
            packet.next_pc,
            packet.reg_write,
            packet.rd,
            packet.rd_data,
            packet.mem_read,
            packet.mem_write,
            packet.mem_addr,
            packet.mem_wdata,
            packet.mem_rdata,
            packet.mem_rmask,
            packet.mem_wmask
        );


        retired++;


        if (packet.pc == completion_pc) begin

            if (packet.reg_write &&
                packet.rd == 5'd31 &&
                packet.rd_data == 32'd1)

                completed = 1;

            else

                $fatal(
                    1,
                    "Invalid completion marker"
                );

        end

    endtask


    // =========================================
    // Save final register state
    // =========================================

    task automatic save_registers();

        fd = $fopen(register_file, "w");

        if (fd == 0)
            $fatal(1, "Cannot create register CSV");

        $fdisplay(fd, "Register,Value_Hex");


        for (int r = 0; r < 32; r++)

            $fdisplay(
                fd,
                "%0d,%08h",
                r,
                model.read_reg(r[4:0])
            );


        $fclose(fd);

    endtask


    // =========================================
    // Save complete final data memory
    // =========================================

    task automatic save_memory();

        fd = $fopen(memory_file, "w");

        if (fd == 0)
            $fatal(1, "Cannot create memory CSV");


        $fdisplay(fd, "Address,Value_Hex");


        for (int addr = 0;
             addr < DMEM_BYTES;
             addr += 4)

            $fdisplay(
                fd,
                "%0d,%08h",
                addr,
                model.read_memory(addr, 4)
            );


        $fclose(fd);

    endtask


    // =========================================
    // Main validation process
    // =========================================

    initial begin

        if ($value$plusargs("SEED=%d", seed))

            $display("Validation seed: %0d", seed);


        hex_file = $sformatf(
            "../programs/hex/rv32i_random_%0d.hex",
            seed
        );

        metadata_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d.csv",
            seed
        );

        result_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d_reference.csv",
            seed
        );

        trace_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d_trace.csv",
            seed
        );

        register_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d_registers.csv",
            seed
        );

        memory_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d_memory.csv",
            seed
        );


        read_metadata();


        model = new();

        model.load_program(hex_file);

        model.reset(32'h00000000);


        trace_fd = $fopen(trace_file, "w");

        if (trace_fd == 0)

            $fatal(1, "Cannot create trace CSV");


        $fdisplay(
            trace_fd,
            "Valid,Order,PC,Instruction,Next_PC,Reg_Write,RD,RD_Data,Mem_Read,Mem_Write,Mem_Addr,Mem_WData,Mem_RData,Mem_RMask,Mem_WMask"
        );


        while (!completed &&
               retired < MAX_RETIREMENTS)

            execute_instruction();


        $fclose(trace_fd);


        // =====================================
        // Final instruction coverage
        // =====================================

        for (int k = 0; k < 37; k++)

            if (instruction_hits[k] > 0)
                unique_instructions++;


        // =====================================
        // Ten final verification checks
        // =====================================

        check_result(
            completed,
            "Program completion not reached"
        );

        check_result(
            !model.faulted,
            "Unexpected reference-model fault"
        );

        check_result(
            model.pc == expected_final_pc,
            "Incorrect final PC"
        );

        check_result(
            model.retired_count == retired,
            "Incorrect model retirement count"
        );

        check_result(
            model.read_reg(5'd0) == 32'd0,
            "Incorrect x0 final value"
        );

        check_result(
            model.read_reg(5'd31) == 32'd1,
            "Incorrect completion register"
        );

        check_result(
            unique_instructions == 37,
            "Executed instruction coverage incomplete"
        );

        check_result(
            retired <= program_instructions-1,
            "Unexpected retirement count"
        );

        check_result(
            load_count > 0 && store_count > 0,
            "Missing memory operations"
        );

        check_result(
            jump_count >= 2,
            "Missing jump operations"
        );


        save_registers();

        save_memory();


        // =====================================
        // Save reference metadata
        // =====================================

        fd = $fopen(result_file, "w");

        if (fd == 0)

            $fatal(1, "Cannot create reference CSV");


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Seed,%0d", seed);

        $fdisplay(fd, "Program_Instructions,%0d",
            program_instructions);

        $fdisplay(fd, "Expected_Retirements,%0d",
            retired);

        $fdisplay(fd, "Expected_Field_Checks,%0d",
            retired * 15);

        $fdisplay(fd, "Completion_PC,%0d",
            completion_pc);

        $fdisplay(fd, "Completion_PC_Hex,%08h",
            completion_pc);

        $fdisplay(fd, "Expected_Final_PC,%0d",
            expected_final_pc);

        $fdisplay(fd, "Executed_Instruction_Kinds,%0d",
            unique_instructions);

        $fdisplay(fd, "Instruction_Coverage,%0.2f",
            100.0 * unique_instructions / 37);

        $fdisplay(fd, "Branch_Taken,%0d",
            branch_taken);

        $fdisplay(fd, "Branch_Not_Taken,%0d",
            branch_not_taken);

        $fdisplay(fd, "Loads,%0d", load_count);

        $fdisplay(fd, "Stores,%0d", store_count);

        $fdisplay(fd, "Jumps,%0d", jump_count);

        $fdisplay(fd, "Completed,%0d", completed);

        $fdisplay(fd, "Reference_Fault,%0d",
            model.faulted);

        $fdisplay(fd, "Total_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Passed,%0d", passed);

        $fdisplay(fd, "Failed,%0d", failed);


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
        // Final terminal report
        // =====================================

        $display("====================================");

        $display(" RANDOM REFERENCE VALIDATION");

        $display("====================================");

        $display("Seed                 : %0d", seed);

        $display("Program instructions : %0d",
            program_instructions);

        $display("Expected retirements : %0d", retired);

        $display("Expected field checks: %0d",
            retired * 15);

        $display("Completion PC        : %08h",
            completion_pc);

        $display("Final PC             : %08h",
            model.pc);

        $display("Instruction coverage : %0d/37",
            unique_instructions);

        $display("Branches taken       : %0d",
            branch_taken);

        $display("Branches not taken   : %0d",
            branch_not_taken);

        $display("Loads                : %0d",
            load_count);

        $display("Stores               : %0d",
            store_count);

        $display("Jumps                : %0d",
            jump_count);

        $display("Total checks         : %0d",
            passed + failed);

        $display("Passed               : %0d", passed);

        $display("Failed               : %0d", failed);


        if (failed != 0)

            $fatal(
                1,
                "RANDOM REFERENCE VALIDATION FAILED"
            );

        $display(
            "RANDOM REFERENCE VALIDATION PASSED"
        );

        $finish;

    end

endmodule
