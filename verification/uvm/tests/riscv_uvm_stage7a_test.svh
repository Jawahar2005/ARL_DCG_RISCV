`ifndef RISCV_UVM_STAGE7A_TEST_SVH
`define RISCV_UVM_STAGE7A_TEST_SVH

class riscv_uvm_stage7a_test extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage7a_test)

    riscv_scoreboard_config scb_cfg;

    riscv_generic_scoreboard generic_scb;

    localparam int EXPECTED_RETIREMENTS = 162;

    localparam int EXPECTED_FIELDS = 2430;

    real register_coverage;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual function void configure_env();

        super.configure_env();

        cfg.program_file =
            "../programs/hex/rv32i_register_test.hex";

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        // Configure the generalized scoreboard.

        scb_cfg =
            riscv_scoreboard_config::
            type_id::create("scb_cfg");

        scb_cfg.program_file =
            "../programs/hex/rv32i_register_test.hex";

        scb_cfg.expected_retirements =
            EXPECTED_RETIREMENTS;

        scb_cfg.completion_pc =
            32'h00000284;

        scb_cfg.completion_rd = 5'd31;

        scb_cfg.completion_value = 32'd1;

        scb_cfg.expected_final_pc =
            32'h00000288;


        // Replace the original scoreboard.

        riscv_scoreboard::type_id::set_type_override(
            riscv_generic_scoreboard::get_type()
        );


        uvm_config_db#(
            riscv_scoreboard_config
        )::set(
            this,
            "env.scoreboard",
            "scb_cfg",
            scb_cfg
        );


        super.build_phase(phase);

    endfunction


    virtual task run_phase(
        uvm_phase phase
    );

        int unsigned execution_cycles;

        logic [31:0] expected_value;

        logic [31:0] actual_value;


        phase.raise_objection(this);


        // =====================================
        // Verify generalized scoreboard creation
        // =====================================

        if (!$cast(generic_scb, env.scoreboard))

            `uvm_fatal(
                "STAGE7A",
                "Generalized scoreboard override failed"
            )


        check_result(
            generic_scb != null,
            "Generalized scoreboard missing"
        );

        check_result(
            generic_scb.scb_cfg.is_valid(),
            "Invalid scoreboard configuration"
        );

        check_result(
            generic_scb.scb_cfg.expected_retirements ==
                EXPECTED_RETIREMENTS,
            "Incorrect expected retirement count"
        );


        // =====================================
        // Execute register stress program
        // =====================================

        reset_processor(5);

        execution_cycles = 0;


        while (
            !generic_scb.completed &&
            execution_cycles < 1000
        ) begin

            run_processor(1);

            execution_cycles++;

        end


        halt_processor(5);


        // =====================================
        // Architectural correctness checks
        // =====================================

        check_result(
            generic_scb.completed,
            "Register stress program did not complete"
        );

        check_result(
            generic_scb.packet_count ==
                EXPECTED_RETIREMENTS,
            "Incorrect retirement packet count"
        );

        check_result(
            generic_scb.matched_packets ==
                EXPECTED_RETIREMENTS,
            "Incorrect matched packet count"
        );

        check_result(
            generic_scb.mismatched_packets == 0,
            "Architectural mismatch detected"
        );

        check_result(
            generic_scb.field_checks ==
                EXPECTED_FIELDS,
            "Incorrect field comparison count"
        );

        check_result(
            generic_scb.field_passed ==
                EXPECTED_FIELDS,
            "Incorrect passed field count"
        );

        check_result(
            generic_scb.field_failed == 0,
            "Architectural field failure"
        );

        check_result(
            generic_scb.final_state_ok(),
            "Incorrect final architectural state"
        );

        check_result(
            vif.instruction_count ==
                EXPECTED_RETIREMENTS,
            "Incorrect DUT instruction count"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "Unexpected processor fault"
        );

        check_result(
            vif.halted === 1'b1,
            "Processor did not halt"
        );


        // =====================================
        // Independent analytical register checks
        // =====================================

        for (int r = 0; r < 32; r++) begin

            case (r)

                0: expected_value = 32'd0;

                30: expected_value = 32'd0;

                31: expected_value = 32'd1;

                default:
                    expected_value =
                        -2 * (r + 99);

            endcase


            actual_value =
                generic_scb.model.read_reg(r[4:0]);


            check_result(
                actual_value === expected_value,
                $sformatf(
                    "Register x%0d expected=%08h actual=%08h",
                    r,
                    expected_value,
                    actual_value
                )
            );


            `uvm_info(
                "REG_CHECK",
                $sformatf(
                    "x%0d expected=%08h actual=%08h",
                    r,
                    expected_value,
                    actual_value
                ),
                UVM_MEDIUM
            )

        end


        // =====================================
        // Functional coverage checks
        // =====================================

        register_coverage =
            env.coverage_collector.instruction_cov
                .register_cg.get_inst_coverage();


        check_result(
            register_coverage >= 99.999,
            "Destination register coverage incomplete"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .total_samples ==
                    EXPECTED_RETIREMENTS,
            "Incorrect instruction coverage samples"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .unknown_samples == 0,
            "Unknown instruction sampled"
        );

        check_result(
            env.agent.retire_monitor.packet_count ==
                EXPECTED_RETIREMENTS,
            "Incorrect retirement monitor count"
        );

        check_result(
            env.coverage_collector.power_cov
                .invalid_samples == 0,
            "Invalid power counter sample"
        );

        check_result(
            env.coverage_collector.power_cov
                .total_samples ==
            env.agent.power_monitor.packet_count,
            "Power monitor connection mismatch"
        );


        write_results();


        if (failed != 0 ||
            generic_scb.field_failed != 0)

            `uvm_fatal(
                "STAGE7A",
                "UVM STAGE 7A VERIFICATION FAILED"
            )

        else

            `uvm_info(
                "STAGE7A",
                "UVM STAGE 7A VERIFICATION PASSED",
                UVM_NONE
            )


        phase.drop_objection(this);

    endtask


    function void write_results();

        int fd;

        string filename;


        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7a_D%0d.csv",
            vif.active_power_mode
        );


        fd = $fopen(filename, "w");

        if (fd == 0)

            `uvm_fatal(
                "CSV",
                "Cannot create Stage 7A results"
            )


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd, "Retirement_Packets,%0d",
            generic_scb.packet_count);

        $fdisplay(fd, "Matched_Packets,%0d",
            generic_scb.matched_packets);

        $fdisplay(fd, "Mismatched_Packets,%0d",
            generic_scb.mismatched_packets);

        $fdisplay(fd, "Field_Checks,%0d",
            generic_scb.field_checks);

        $fdisplay(fd, "Field_Passed,%0d",
            generic_scb.field_passed);

        $fdisplay(fd, "Field_Failed,%0d",
            generic_scb.field_failed);

        $fdisplay(fd, "Register_Coverage,%0.2f",
            register_coverage);

        $fdisplay(fd, "Register_Value_Checks,32");

        $fdisplay(fd, "Instruction_Samples,%0d",
            env.coverage_collector.instruction_cov
                .total_samples);

        $fdisplay(fd, "Unknown_Instructions,%0d",
            env.coverage_collector.instruction_cov
                .unknown_samples);

        $fdisplay(fd, "Explicit_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Total_Checks,%0d",
            generic_scb.field_checks +
            passed + failed);

        $fdisplay(fd, "Passed,%0d",
            generic_scb.field_passed + passed);

        $fdisplay(fd, "Failed,%0d",
            generic_scb.field_failed + failed);


        $fclose(fd);


        $display("================================");
        $display(" UVM STAGE 7A RESULTS");
        $display("================================");

        $display("Power mode       : %0d",
            vif.active_power_mode);

        $display("Retirements      : %0d",
            generic_scb.packet_count);

        $display("Register coverage: %0.2f%%",
            register_coverage);

        $display("Field checks     : %0d",
            generic_scb.field_checks);

        $display("Explicit checks  : %0d",
            passed + failed);

        $display("Total checks     : %0d",
            generic_scb.field_checks +
            passed + failed);

        $display("Passed           : %0d",
            generic_scb.field_passed + passed);

        $display("Failed           : %0d",
            generic_scb.field_failed + failed);

    endfunction

endclass

`endif
