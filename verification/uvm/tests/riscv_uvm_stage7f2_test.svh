`ifndef RISCV_UVM_STAGE7F2_TEST_SVH
`define RISCV_UVM_STAGE7F2_TEST_SVH

class riscv_uvm_stage7f2_test extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage7f2_test)

    riscv_random_program_config random_cfg;
    riscv_scoreboard_config scb_cfg;
    riscv_generic_scoreboard generic_scb;

    int unsigned program_seed = 2026;
    int unsigned run_cycles = 0;

    localparam int MAX_RUN_CYCLES = 5000;

    function new(
        string name,
        uvm_component parent
    );
        super.new(name,parent);
    endfunction


    // =====================================
    // Environment configuration
    // =====================================

    virtual function void configure_env();

        super.configure_env();

        cfg.program_file =
            random_cfg.program_file;

    endfunction


    // =====================================
    // Build phase
    // =====================================

    virtual function void build_phase(
        uvm_phase phase
    );

        if ($value$plusargs(
            "PROGRAM_SEED=%d",program_seed
        )) begin

            `uvm_info(
                "RANDOM_TEST",
                $sformatf(
                    "Selected program seed %0d",
                    program_seed
                ),
                UVM_LOW
            )

        end

        random_cfg =
            riscv_random_program_config::
            type_id::create("random_cfg");

        random_cfg.configure_seed(program_seed);

        if (!random_cfg.load_metadata())
            `uvm_fatal(
                "RANDOM_TEST",
                "Cannot load random program metadata"
            )

        if (!random_cfg.is_valid())
            `uvm_fatal(
                "RANDOM_TEST",
                "Invalid random program configuration"
            )

        scb_cfg =
            random_cfg.create_scoreboard_config();

        if (scb_cfg == null)
            `uvm_fatal(
                "RANDOM_TEST",
                "Cannot create scoreboard configuration"
            )

        riscv_scoreboard::type_id::set_type_override(
            riscv_generic_scoreboard::get_type()
        );

        uvm_config_db #(riscv_scoreboard_config)::set(
            this,
            "env.scoreboard",
            "scb_cfg",
            scb_cfg
        );

        super.build_phase(phase);

        random_cfg.print_summary();

    endfunction


    // =====================================
    // Configuration checks: 5
    // =====================================

    function void verify_configuration();

        check_result(
            random_cfg.is_valid(),
            "Random configuration invalid"
        );

        check_result(
            scb_cfg.is_valid(),
            "Scoreboard configuration invalid"
        );

        check_result(
            generic_scb != null,
            "Generic scoreboard missing"
        );

        check_result(
            cfg.program_file ==
                random_cfg.program_file,
            "Environment program mismatch"
        );

        check_result(
            scb_cfg.expected_retirements ==
                random_cfg.expected_retirements,
            "Retirement configuration mismatch"
        );

    endfunction


    // =====================================
    // Architectural checks: 12
    // =====================================

    function void verify_architecture();

        check_result(
            generic_scb.completed,
            "Completion marker missing"
        );

        check_result(
            generic_scb.packet_count ==
                random_cfg.expected_retirements,
            "Retirement count mismatch"
        );

        check_result(
            generic_scb.matched_packets ==
                random_cfg.expected_retirements,
            "Matched packet count mismatch"
        );

        check_result(
            generic_scb.mismatched_packets == 0,
            "Architectural packet mismatch"
        );

        check_result(
            generic_scb.field_checks ==
                random_cfg.expected_field_checks,
            "Field comparison count mismatch"
        );

        check_result(
            generic_scb.field_passed ==
                random_cfg.expected_field_checks,
            "Field pass count mismatch"
        );

        check_result(
            generic_scb.field_failed == 0,
            "Architectural field failure"
        );

        check_result(
            generic_scb.final_state_ok(),
            "Final scoreboard state incorrect"
        );

        check_result(
            generic_scb.model.pc ==
                random_cfg.expected_final_pc,
            "Reference final PC mismatch"
        );

        check_result(
            generic_scb.model.read_reg(31)
                === 32'd1,
            "Completion register mismatch"
        );

        check_result(
            generic_scb.model.read_reg(0)
                === 32'd0,
            "Reference x0 corruption"
        );

        check_result(
            !generic_scb.model.faulted,
            "Reference execution fault"
        );

    endfunction


    // =====================================
    // DUT status checks: 5
    // =====================================

    function void verify_dut_status();

        check_result(
            vif.instruction_count ==
                random_cfg.expected_retirements,
            "DUT instruction counter mismatch"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "Unexpected DUT fault"
        );

        check_result(
            vif.halted === 1'b1,
            "DUT halt failed"
        );

        check_result(
            run_cycles < MAX_RUN_CYCLES,
            "Execution timeout"
        );

        check_result(
            !$isunknown(vif.current_pc),
            "Unknown DUT PC"
        );

    endfunction


    // =====================================
    // Coverage checks: 5
    // =====================================

    function void verify_coverage();

        check_result(
            env.coverage_collector.instruction_cov.
                total_samples ==
                random_cfg.expected_retirements,
            "Instruction sample mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov.
                unknown_samples == 0,
            "Unknown instruction samples"
        );

        check_result(
            env.coverage_collector.instruction_cov.
                get_unique_count() ==
                random_cfg.expected_instruction_kinds,
            "Instruction type coverage incomplete"
        );

        check_result(
            env.coverage_collector.instruction_cov.
                get_instruction_coverage() >= 99.999,
            "Instruction coverage below target"
        );

        check_result(
            env.coverage_collector.power_cov.
                invalid_samples == 0,
            "Invalid power coverage samples"
        );

    endfunction


    // =====================================
    // Monitor checks: 2
    // =====================================

    function void verify_monitors();

        check_result(
            env.agent.retire_monitor.packet_count ==
                random_cfg.expected_retirements,
            "Retirement monitor mismatch"
        );

        check_result(
            env.agent.power_monitor.packet_count ==
            env.coverage_collector.power_cov.total_samples,
            "Power monitor sample mismatch"
        );

    endfunction


    // =====================================
    // Run phase
    // =====================================

    virtual task run_phase(uvm_phase phase);

        phase.raise_objection(this);

        if (!$cast(generic_scb,env.scoreboard))
            `uvm_fatal(
                "RANDOM_TEST",
                "Generic scoreboard override failed"
            )

        verify_configuration();

        if (failed != 0)
            `uvm_fatal(
                "RANDOM_TEST",
                "Configuration checks failed"
            )

        reset_processor(5);

        while (!generic_scb.completed &&
               run_cycles < MAX_RUN_CYCLES) begin

            run_processor(1);

            run_cycles++;

            if (vif.fault_halted === 1'b1)
                break;

        end

        halt_processor(5);

        verify_architecture();
        verify_dut_status();
        verify_coverage();
        verify_monitors();

        write_results();

        if (failed != 0 ||
            generic_scb.field_failed != 0)

            `uvm_fatal(
                "RANDOM_TEST",
                "UVM STAGE 7F.2 VERIFICATION FAILED"
            )

        `uvm_info(
            "RANDOM_TEST",
            "UVM STAGE 7F.2 VERIFICATION PASSED",
            UVM_NONE
        )

        phase.drop_objection(this);

    endtask


    // =====================================
    // CSV reporting
    // =====================================

    function void write_results();

        int fd;
        string filename;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7f2_seed%0d_D%0d.csv",
            program_seed,
            vif.active_power_mode
        );

        fd = $fopen(filename,"w");

        if (fd == 0)
            `uvm_fatal(
                "RANDOM_TEST",
                "Cannot create random result CSV"
            )

        $fdisplay(fd,"Metric,Value");

        $fdisplay(fd,"Seed,%0d",
            program_seed);

        $fdisplay(fd,"Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd,"Program_Instructions,%0d",
            random_cfg.program_instructions);

        $fdisplay(fd,"Expected_Retirements,%0d",
            random_cfg.expected_retirements);

        $fdisplay(fd,"Retirement_Packets,%0d",
            generic_scb.packet_count);

        $fdisplay(fd,"Matched_Packets,%0d",
            generic_scb.matched_packets);

        $fdisplay(fd,"Mismatched_Packets,%0d",
            generic_scb.mismatched_packets);

        $fdisplay(fd,"Expected_Field_Checks,%0d",
            random_cfg.expected_field_checks);

        $fdisplay(fd,"Field_Checks,%0d",
            generic_scb.field_checks);

        $fdisplay(fd,"Field_Passed,%0d",
            generic_scb.field_passed);

        $fdisplay(fd,"Field_Failed,%0d",
            generic_scb.field_failed);

        $fdisplay(fd,"Completion_PC,%0d",
            random_cfg.completion_pc);

        $fdisplay(fd,"Expected_Final_PC,%0d",
            random_cfg.expected_final_pc);

        $fdisplay(fd,"Reference_Final_PC,%0d",
            generic_scb.model.pc);

        $fdisplay(fd,"Completed,%0d",
            generic_scb.completed);

        $fdisplay(fd,"Reference_Fault,%0d",
            generic_scb.model.faulted);

        $fdisplay(fd,"DUT_Fault,%0d",
            vif.fault_halted);

        $fdisplay(fd,"Run_Cycles,%0d",
            run_cycles);

        $fdisplay(fd,"Cycle_Count,%0d",
            vif.cycle_count);

        $fdisplay(fd,"Instruction_Count,%0d",
            vif.instruction_count);

        $fdisplay(fd,"Stall_Count,%0d",
            vif.stall_count);

        $fdisplay(fd,"Redirect_Count,%0d",
            vif.redirect_count);

        $fdisplay(fd,"Instruction_Kinds,%0d",
            env.coverage_collector.instruction_cov.
                get_unique_count());

        $fdisplay(fd,"Instruction_Coverage,%0.4f",
            env.coverage_collector.instruction_cov.
                get_instruction_coverage());

        $fdisplay(fd,"Possible_Bank_Edges,%0d",
            vif.possible_bank_edges);

        $fdisplay(fd,"Actual_Bank_Edges,%0d",
            vif.actual_bank_edges);

        $fdisplay(fd,"Suppressed_Bank_Edges,%0d",
            vif.suppressed_bank_edges);

        $fdisplay(fd,"Possible_Bit_Edges,%0d",
            vif.possible_bit_edges);

        $fdisplay(fd,"Actual_Bit_Edges,%0d",
            vif.actual_bit_edges);

        $fdisplay(fd,"Suppressed_Bit_Edges,%0d",
            vif.suppressed_bit_edges);

        $fdisplay(fd,"Explicit_Checks,%0d",
            passed+failed);

        $fdisplay(fd,"Total_Checks,%0d",
            passed+failed+
            generic_scb.field_checks);

        $fdisplay(fd,"Passed,%0d",
            passed+generic_scb.field_passed);

        $fdisplay(fd,"Failed,%0d",
            failed+generic_scb.field_failed);

        $fclose(fd);

    endfunction

endclass

`endif
