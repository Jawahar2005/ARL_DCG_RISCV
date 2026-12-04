`ifndef RISCV_RANDOM_PROGRAM_CONFIG_SVH
`define RISCV_RANDOM_PROGRAM_CONFIG_SVH

class riscv_random_program_config extends uvm_object;

    `uvm_object_utils(riscv_random_program_config)

    int unsigned seed = 2026;

    string program_file;
    string metadata_file;

    int unsigned program_instructions;
    int unsigned expected_retirements;
    int unsigned expected_field_checks;

    logic [31:0] completion_pc;
    logic [31:0] expected_final_pc;

    int unsigned expected_instruction_kinds;

    int unsigned expected_branch_taken;
    int unsigned expected_branch_not_taken;
    int unsigned expected_loads;
    int unsigned expected_stores;
    int unsigned expected_jumps;

    int unsigned reference_completed;
    int unsigned reference_fault;

    int unsigned reference_checks;
    int unsigned reference_passed;
    int unsigned reference_failed;

    bit loaded = 0;

    function new(
        string name = "riscv_random_program_config"
    );
        super.new(name);
    endfunction


    function void configure_seed(
        int unsigned selected_seed
    );

        seed = selected_seed;

        loaded = 0;

        program_file = $sformatf(
            "../programs/hex/rv32i_random_%0d.hex",
            seed
        );

        metadata_file = $sformatf(
            "../reports/uvm/results/rv32i_random_%0d_reference.csv",
            seed
        );

    endfunction


    function bit load_metadata();

        int fd;
        int hex_fd;
        int status;
        int comma_index;

        string line;
        string key;
        string value;

        int unsigned numeric_value;

        bit seen[string];

        loaded = 0;

        hex_fd = $fopen(program_file, "r");

        if (hex_fd == 0) begin

            `uvm_error(
                "RANDOM_CONFIG",
                $sformatf(
                    "Cannot open program: %s",
                    program_file
                )
            )

            return 0;

        end

        $fclose(hex_fd);

        fd = $fopen(metadata_file, "r");

        if (fd == 0) begin

            `uvm_error(
                "RANDOM_CONFIG",
                $sformatf(
                    "Cannot open metadata: %s",
                    metadata_file
                )
            )

            return 0;

        end

        while ($fgets(line, fd) != 0) begin

            comma_index = -1;

            for (int i = 0; i < line.len(); i++) begin

                if (line.getc(i) == 8'h2c) begin
                    comma_index = i;
                    break;
                end

            end

            if (comma_index <= 0)
                continue;

            if (comma_index >= line.len()-1)
                continue;

            key = line.substr(
                0, comma_index-1
            );

            value = line.substr(
                comma_index+1,
                line.len()-1
            );

            if (key == "Metric")
                continue;

            numeric_value = 0;

            status = $sscanf(
                value, "%d", numeric_value
            );

            if (status != 1)
                continue;

            if (seen.exists(key)) begin

                $fclose(fd);

                `uvm_error(
                    "RANDOM_CONFIG",
                    $sformatf(
                        "Duplicate metadata key: %s",
                        key
                    )
                )

                return 0;

            end

            seen[key] = 1;

            case (key)

                "Seed": begin

                    if (numeric_value != seed) begin

                        $fclose(fd);

                        `uvm_error(
                            "RANDOM_CONFIG",
                            "Metadata seed mismatch"
                        )

                        return 0;

                    end

                end

                "Program_Instructions":
                    program_instructions =
                        numeric_value;

                "Expected_Retirements":
                    expected_retirements =
                        numeric_value;

                "Expected_Field_Checks":
                    expected_field_checks =
                        numeric_value;

                "Completion_PC":
                    completion_pc =
                        numeric_value;

                "Expected_Final_PC":
                    expected_final_pc =
                        numeric_value;

                "Executed_Instruction_Kinds":
                    expected_instruction_kinds =
                        numeric_value;

                "Branch_Taken":
                    expected_branch_taken =
                        numeric_value;

                "Branch_Not_Taken":
                    expected_branch_not_taken =
                        numeric_value;

                "Loads":
                    expected_loads =
                        numeric_value;

                "Stores":
                    expected_stores =
                        numeric_value;

                "Jumps":
                    expected_jumps =
                        numeric_value;

                "Completed":
                    reference_completed =
                        numeric_value;

                "Reference_Fault":
                    reference_fault =
                        numeric_value;

                "Total_Checks":
                    reference_checks =
                        numeric_value;

                "Passed":
                    reference_passed =
                        numeric_value;

                "Failed":
                    reference_failed =
                        numeric_value;

                default: begin
                end

            endcase

        end

        $fclose(fd);

        if (!seen.exists("Seed") ||
            !seen.exists("Program_Instructions") ||
            !seen.exists("Expected_Retirements") ||
            !seen.exists("Expected_Field_Checks") ||
            !seen.exists("Completion_PC") ||
            !seen.exists("Expected_Final_PC") ||
            !seen.exists("Executed_Instruction_Kinds") ||
            !seen.exists("Branch_Taken") ||
            !seen.exists("Branch_Not_Taken") ||
            !seen.exists("Loads") ||
            !seen.exists("Stores") ||
            !seen.exists("Jumps") ||
            !seen.exists("Completed") ||
            !seen.exists("Reference_Fault") ||
            !seen.exists("Total_Checks") ||
            !seen.exists("Passed") ||
            !seen.exists("Failed")) begin

            `uvm_error(
                "RANDOM_CONFIG",
                "Required metadata fields missing"
            )

            return 0;

        end

        loaded = 1;

        if (!is_valid()) begin

            loaded = 0;

            `uvm_error(
                "RANDOM_CONFIG",
                "Metadata validation failed"
            )

            return 0;

        end

        return 1;

    endfunction


    function bit is_valid();

        return (

            loaded &&

            program_file != "" &&
            metadata_file != "" &&

            program_instructions > 0 &&
            program_instructions <= 1024 &&

            expected_retirements > 0 &&
            expected_retirements <=
                program_instructions &&

            expected_field_checks ==
                15 * expected_retirements &&

            completion_pc[1:0] == 2'b00 &&

            completion_pc <
                program_instructions * 4 &&

            expected_final_pc ==
                completion_pc + 4 &&

            expected_instruction_kinds == 37 &&

            expected_branch_taken > 0 &&
            expected_branch_not_taken > 0 &&

            expected_loads > 0 &&
            expected_stores > 0 &&
            expected_jumps > 0 &&

            reference_completed == 1 &&
            reference_fault == 0 &&

            reference_checks > 0 &&
            reference_passed == reference_checks &&
            reference_failed == 0

        );

    endfunction


    function riscv_scoreboard_config
        create_scoreboard_config();

        riscv_scoreboard_config result;

        if (!is_valid())
            return null;

        result = riscv_scoreboard_config::
                 type_id::create("random_scb_cfg");

        result.program_file =
            program_file;

        result.expected_retirements =
            expected_retirements;

        result.completion_pc =
            completion_pc;

        result.completion_rd = 5'd31;

        result.completion_value = 32'd1;

        result.expected_final_pc =
            expected_final_pc;

        return result;

    endfunction


    function void print_summary();

        `uvm_info(
            "RANDOM_CONFIG",
            $sformatf(
                "Seed=%0d Program=%s Instructions=%0d Retirements=%0d Field_Checks=%0d Completion_PC=%08h Final_PC=%08h",
                seed,
                program_file,
                program_instructions,
                expected_retirements,
                expected_field_checks,
                completion_pc,
                expected_final_pc
            ),
            UVM_LOW
        )

        `uvm_info(
            "RANDOM_CONFIG",
            $sformatf(
                "Instruction_Kinds=%0d Branch_Taken=%0d Branch_Not_Taken=%0d Loads=%0d Stores=%0d Jumps=%0d",
                expected_instruction_kinds,
                expected_branch_taken,
                expected_branch_not_taken,
                expected_loads,
                expected_stores,
                expected_jumps
            ),
            UVM_LOW
        )

    endfunction

endclass

`endif
