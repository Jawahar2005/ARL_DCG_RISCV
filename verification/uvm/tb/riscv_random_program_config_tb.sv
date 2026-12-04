`timescale 1ns/1ps

module riscv_random_program_config_tb;

    import uvm_pkg::*;
    import rv32i_reference_pkg::*;
    import riscv_uvm_pkg::*;

    logic clk = 1'b0;

    riscv_uvm_if vif(clk);

    riscv_random_program_config random_cfg;
    riscv_scoreboard_config scb_cfg;

    int unsigned passed = 0;
    int unsigned failed = 0;

    int unsigned valid_seeds = 0;
    int unsigned total_retirements = 0;
    int unsigned total_expected_fields = 0;

    int fd;


    task automatic check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)
            passed++;
        else begin
            failed++;
            $error("%s",message);
        end

    endtask


    initial begin

        fd = $fopen(
            "../reports/uvm/results/uvm_stage7f1_seeds.csv",
            "w"
        );

        if (fd == 0)
            $fatal(1,"Cannot create seed CSV");

        $fdisplay(
            fd,
            "Seed,Program_Instructions,Expected_Retirements,Expected_Field_Checks,Completion_PC,Final_PC,Passed,Failed,Status"
        );

        for (int seed = 2026;
                 seed <= 2035;
                 seed++) begin

            int unsigned before_passed;
            int unsigned before_failed;

            bit load_ok;

            before_passed = passed;
            before_failed = failed;

            random_cfg =
                riscv_random_program_config::
                type_id::create(
                    $sformatf("cfg_%0d",seed)
                );

            random_cfg.configure_seed(seed);

            load_ok = random_cfg.load_metadata();

            // Check 1

            check_result(
                load_ok,
                "Metadata loading failed"
            );

            if (!load_ok)
                $fatal(1,
                    "Cannot continue seed %0d",seed);

            // Check 2

            check_result(
                random_cfg.seed == seed,
                "Seed mismatch"
            );

            // Check 3

            check_result(
                random_cfg.is_valid(),
                "Invalid random configuration"
            );

            // Check 4

            check_result(
                random_cfg.expected_retirements > 0,
                "Invalid retirement count"
            );

            // Check 5

            check_result(
                random_cfg.expected_field_checks ==
                15 * random_cfg.expected_retirements,
                "Incorrect field count"
            );

            // Check 6

            check_result(
                random_cfg.expected_instruction_kinds
                    == 37,
                "Instruction coverage incomplete"
            );

            // Check 7

            check_result(
                random_cfg.reference_completed == 1,
                "Reference did not complete"
            );

            // Check 8

            check_result(
                random_cfg.reference_fault == 0,
                "Reference fault"
            );

            // Check 9

            check_result(
                random_cfg.reference_failed == 0,
                "Reference checks failed"
            );

            scb_cfg =
                random_cfg.create_scoreboard_config();

            // Check 10

            check_result(
                scb_cfg != null,
                "Scoreboard configuration missing"
            );

            if (scb_cfg == null)
                $fatal(1,
                    "Null scoreboard configuration");

            // Check 11

            check_result(
                scb_cfg.is_valid(),
                "Invalid scoreboard configuration"
            );

            // Check 12

            check_result(
                scb_cfg.program_file ==
                random_cfg.program_file,
                "Program path mismatch"
            );

            // Check 13

            check_result(
                scb_cfg.expected_retirements ==
                random_cfg.expected_retirements,
                "Retirement configuration mismatch"
            );

            // Check 14

            check_result(
                scb_cfg.completion_pc ==
                random_cfg.completion_pc,
                "Completion PC mismatch"
            );

            // Check 15

            check_result(
                scb_cfg.expected_final_pc ==
                random_cfg.expected_final_pc,
                "Final PC mismatch"
            );

            // Check 16

            check_result(
                scb_cfg.completion_rd == 5'd31,
                "Completion register mismatch"
            );

            // Check 17

            check_result(
                scb_cfg.completion_value == 32'd1,
                "Completion value mismatch"
            );

            random_cfg.print_summary();

            total_retirements +=
                random_cfg.expected_retirements;

            total_expected_fields +=
                random_cfg.expected_field_checks;

            if (failed == before_failed)
                valid_seeds++;

            $fdisplay(
                fd,
                "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%s",
                seed,
                random_cfg.program_instructions,
                random_cfg.expected_retirements,
                random_cfg.expected_field_checks,
                random_cfg.completion_pc,
                random_cfg.expected_final_pc,
                passed-before_passed,
                failed-before_failed,
                (failed == before_failed) ?
                    "Passed" : "Failed"
            );

        end

        $fclose(fd);

        // Aggregate checks: 3

        check_result(
            valid_seeds == 10,
            "Not all seeds passed"
        );

        check_result(
            total_retirements > 0,
            "Invalid aggregate retirement count"
        );

        check_result(
            total_expected_fields ==
                15 * total_retirements,
            "Aggregate field count mismatch"
        );

        fd = $fopen(
            "../reports/uvm/results/uvm_stage7f1.csv",
            "w"
        );

        if (fd == 0)
            $fatal(1,"Cannot create summary CSV");

        $fdisplay(fd,"Metric,Value");
        $fdisplay(fd,"Total_Seeds,10");
        $fdisplay(fd,"Valid_Seeds,%0d",valid_seeds);

        $fdisplay(fd,"Expected_Retirements,%0d",
            total_retirements);

        $fdisplay(fd,"Expected_Field_Checks,%0d",
            total_expected_fields);

        $fdisplay(fd,"Total_Checks,%0d",
            passed+failed);

        $fdisplay(fd,"Passed,%0d",passed);
        $fdisplay(fd,"Failed,%0d",failed);

        $fclose(fd);

        $display("================================");
        $display("Valid seeds  : %0d",valid_seeds);
        $display("Total checks : %0d",passed+failed);
        $display("Passed       : %0d",passed);
        $display("Failed       : %0d",failed);
        $display("================================");

        if (failed != 0)
            $fatal(1,
                "UVM STAGE 7F.1 VERIFICATION FAILED");

        $display(
            "UVM STAGE 7F.1 VERIFICATION PASSED"
        );

        $finish;

    end

endmodule
