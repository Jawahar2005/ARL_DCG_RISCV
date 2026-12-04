`ifndef RISCV_UVM_STAGE7E4_TEST_SVH
`define RISCV_UVM_STAGE7E4_TEST_SVH

class riscv_uvm_stage7e4_test extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage7e4_test)

    localparam int EXPECTED_RETIREMENTS = 935;
    localparam int EXPECTED_FIELDS = 14025;

    riscv_scoreboard_config scb_cfg;
    riscv_generic_scoreboard generic_scb;

    riscv_dependency_subscriber dependency_sub;
    riscv_dependency_coverage dep_cov;

    logic [31:0] expected_regs[32];

    int unsigned run_cycles = 0;

    function new(
        string name,
        uvm_component parent
    );
        super.new(name, parent);
    endfunction


    // =====================================
    // Environment configuration
    // =====================================

    virtual function void configure_env();

        super.configure_env();

        cfg.program_file =
            "../programs/hex/rv32i_dependency_test.hex";

    endfunction


    // =====================================
    // Build phase
    // =====================================

    virtual function void build_phase(
        uvm_phase phase
    );

        scb_cfg = riscv_scoreboard_config::
                  type_id::create("scb_cfg");

        scb_cfg.program_file =
            "../programs/hex/rv32i_dependency_test.hex";

        scb_cfg.expected_retirements =
            EXPECTED_RETIREMENTS;

        scb_cfg.completion_pc = 32'h00000f88;
        scb_cfg.completion_rd = 5'd31;
        scb_cfg.completion_value = 32'd1;
        scb_cfg.expected_final_pc = 32'h00000f8c;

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

        dependency_sub =
            riscv_dependency_subscriber::
            type_id::create("dependency_sub", this);

    endfunction


    // =====================================
    // Connect phase
    // =====================================

    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        env.agent.retire_ap.connect(
            dependency_sub.analysis_export
        );

    endfunction


    // =====================================
    // Analytical expected register values
    // =====================================

    function void initialize_expected_regs();

        foreach (expected_regs[r])
            expected_regs[r] = 0;

        expected_regs[1]  = 30;
        expected_regs[2]  = 60;
        expected_regs[3]  = 90;
        expected_regs[4]  = 150;
        expected_regs[5]  = 300;
        expected_regs[6]  = 150;
        expected_regs[7]  = 30;
        expected_regs[8]  = 306;
        expected_regs[9]  = 307;
        expected_regs[10] = 307;
        expected_regs[11] = 614;
        expected_regs[12] = 307;
        expected_regs[13] = 516;
        expected_regs[14] = 307;
        expected_regs[15] = 307;
        expected_regs[16] = 307;
        expected_regs[17] = 307;
        expected_regs[18] = 307;
        expected_regs[19] = 520;
        expected_regs[20] = 308;
        expected_regs[21] = 308;
        expected_regs[28] = 512;
        expected_regs[31] = 1;

    endfunction


    // =====================================
    // Register checks: 32
    // =====================================

    function void verify_registers();

        logic [31:0] actual;

        initialize_expected_regs();

        foreach (expected_regs[r]) begin

            actual = generic_scb.model.read_reg(r);

            check_result(
                actual === expected_regs[r],
                $sformatf(
                    "x%0d expected=%08h actual=%08h",
                    r, expected_regs[r], actual
                )
            );

            `uvm_info(
                "DEPENDENCY_REGISTER",
                $sformatf(
                    "x%0d Expected=%08h Actual=%08h",
                    r, expected_regs[r], actual
                ),
                UVM_LOW
            )

        end

    endfunction


    // =====================================
    // Memory checks: 3
    // =====================================

    function void verify_memory();

        check_result(
            generic_scb.model.read_memory(512,4)
                === 32'd307,
            "Memory 0x200 mismatch"
        );

        check_result(
            generic_scb.model.read_memory(516,4)
                === 32'd307,
            "Memory 0x204 mismatch"
        );

        check_result(
            generic_scb.model.read_memory(520,4)
                === 32'd308,
            "Memory 0x208 mismatch"
        );

    endfunction


    // =====================================
    // Dependency checks: 31
    // =====================================

    function void verify_dependencies();

        // General checks: 10

        check_result(
            dependency_sub.received_packets ==
                EXPECTED_RETIREMENTS,
            "Subscriber packet count mismatch"
        );

        check_result(
            dep_cov.total_samples ==
                EXPECTED_RETIREMENTS,
            "Dependency sample count mismatch"
        );

        check_result(
            dep_cov.invalid_samples == 0,
            "Invalid dependency samples"
        );

        check_result(
            dep_cov.raw_dependencies > 0,
            "Missing RAW dependencies"
        );

        check_result(
            dep_cov.raw_instructions > 0,
            "Missing dependent instructions"
        );

        check_result(
            dep_cov.immediate_raw > 0,
            "Missing adjacent RAW dependencies"
        );

        check_result(
            dep_cov.load_use_dependencies > 0,
            "Missing load-use dependencies"
        );

        check_result(
            dep_cov.raw_dependencies >=
                dep_cov.raw_instructions,
            "RAW accounting mismatch"
        );

        check_result(
            dep_cov.get_covered_bins() == 18,
            "Missing dependency bins"
        );

        check_result(
            dep_cov.coverage_complete(),
            "Dependency coverage incomplete"
        );

        // Distance bins: 4

        foreach (dep_cov.distance_hits[i])
            check_result(
                dep_cov.distance_hits[i] > 0,
                $sformatf("Missing distance bin %0d",i)
            );

        // Source bins: 3

        foreach (dep_cov.source_hits[i])
            check_result(
                dep_cov.source_hits[i] > 0,
                $sformatf("Missing source bin %0d",i)
            );

        // Relationship bins: 7

        foreach (dep_cov.relationship_hits[i])
            check_result(
                dep_cov.relationship_hits[i] > 0,
                $sformatf(
                    "Missing relationship bin %0d",i
                )
            );

        // Additional categories: 4

        check_result(
            dep_cov.waw_dependencies > 0,
            "Missing WAW"
        );

        check_result(
            dep_cov.war_dependencies > 0,
            "Missing WAR"
        );

        check_result(
            dep_cov.zero_source_uses > 0,
            "Missing x0 reads"
        );

        check_result(
            dep_cov.zero_write_attempts > 0,
            "Missing x0 write attempts"
        );

        // Native covergroups: 3

        check_result(
            dep_cov.raw_distance_cg.get_inst_coverage()
                >= 99.999,
            "RAW distance coverage incomplete"
        );

        check_result(
            dep_cov.source_cg.get_inst_coverage()
                >= 99.999,
            "Source coverage incomplete"
        );

        check_result(
            dep_cov.relationship_cg.get_inst_coverage()
                >= 99.999,
            "Relationship coverage incomplete"
        );

    endfunction


    // =====================================
    // Architectural checks: 11
    // =====================================

    function void verify_architecture();

        check_result(
            generic_scb.completed,
            "Completion marker missing"
        );

        check_result(
            generic_scb.packet_count ==
                EXPECTED_RETIREMENTS,
            "Retirement count mismatch"
        );

        check_result(
            generic_scb.matched_packets ==
                EXPECTED_RETIREMENTS,
            "Matched packet count mismatch"
        );

        check_result(
            generic_scb.mismatched_packets == 0,
            "Architectural mismatch"
        );

        check_result(
            generic_scb.field_checks ==
                EXPECTED_FIELDS,
            "Field check count mismatch"
        );

        check_result(
            generic_scb.field_passed ==
                EXPECTED_FIELDS,
            "Field pass count mismatch"
        );

        check_result(
            generic_scb.field_failed == 0,
            "Failed architectural field checks"
        );

        check_result(
            generic_scb.final_state_ok(),
            "Incorrect final architectural state"
        );

        check_result(
            vif.instruction_count ==
                EXPECTED_RETIREMENTS,
            "DUT instruction counter mismatch"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "Unexpected processor fault"
        );

        check_result(
            vif.halted === 1'b1,
            "Processor failed to halt"
        );

    endfunction


    // =====================================
    // Environment checks: 5
    // =====================================

    function void verify_environment();

        check_result(
            env.agent.retire_monitor.packet_count ==
                EXPECTED_RETIREMENTS,
            "Retirement monitor mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov.
                total_samples == EXPECTED_RETIREMENTS,
            "Instruction sample mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov.
                unknown_samples == 0,
            "Unknown instructions detected"
        );

        check_result(
            env.coverage_collector.power_cov.
                invalid_samples == 0,
            "Invalid power samples"
        );

        check_result(
            env.coverage_collector.power_cov.
                total_samples ==
            env.agent.power_monitor.packet_count,
            "Power monitor sample mismatch"
        );

    endfunction


    // =====================================
    // Run phase
    // =====================================

    virtual task run_phase(uvm_phase phase);

        phase.raise_objection(this);

        if (!$cast(generic_scb, env.scoreboard))
            `uvm_fatal(
                "DEPENDENCY_TEST",
                "Generic scoreboard override failed"
            )

        dep_cov = dependency_sub.dependency_cov;

        // Configuration checks: 4

        check_result(
            generic_scb != null,
            "Generic scoreboard missing"
        );

        check_result(
            scb_cfg.is_valid(),
            "Invalid scoreboard configuration"
        );

        check_result(
            dependency_sub != null,
            "Dependency subscriber missing"
        );

        check_result(
            dep_cov != null,
            "Dependency coverage object missing"
        );

        if (failed != 0)
            `uvm_fatal(
                "DEPENDENCY_TEST",
                "Configuration verification failed"
            )

        reset_processor(5);

        while (!generic_scb.completed &&
               run_cycles < 3000) begin

            run_processor(1);

            run_cycles++;

        end

        halt_processor(5);

        verify_architecture();
        verify_registers();
        verify_memory();
        verify_dependencies();
        verify_environment();

        dep_cov.print_summary();

        write_results();

        if (failed != 0 ||
            generic_scb.field_failed != 0)

            `uvm_fatal(
                "DEPENDENCY_TEST",
                "UVM STAGE 7E.4 VERIFICATION FAILED"
            )

        `uvm_info(
            "DEPENDENCY_TEST",
            "UVM STAGE 7E.4 VERIFICATION PASSED",
            UVM_NONE
        )

        phase.drop_objection(this);

    endtask


    // =====================================
    // CSV results
    // =====================================

    function void write_results();

        int fd;
        string filename;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7e4_D%0d.csv",
            vif.active_power_mode
        );

        fd = $fopen(filename, "w");

        if (fd == 0)
            `uvm_fatal(
                "DEPENDENCY_TEST",
                "Cannot create result CSV"
            )

        $fdisplay(fd,"Metric,Value");

        $fdisplay(fd,"Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd,"Run_Cycles,%0d",
            run_cycles);

        $fdisplay(fd,"Retirement_Packets,%0d",
            generic_scb.packet_count);

        $fdisplay(fd,"Matched_Packets,%0d",
            generic_scb.matched_packets);

        $fdisplay(fd,"Mismatched_Packets,%0d",
            generic_scb.mismatched_packets);

        $fdisplay(fd,"Field_Checks,%0d",
            generic_scb.field_checks);

        $fdisplay(fd,"Field_Passed,%0d",
            generic_scb.field_passed);

        $fdisplay(fd,"Field_Failed,%0d",
            generic_scb.field_failed);

        $fdisplay(fd,"Dependency_Samples,%0d",
            dep_cov.total_samples);

        $fdisplay(fd,"Invalid_Samples,%0d",
            dep_cov.invalid_samples);

        $fdisplay(fd,"RAW_Dependencies,%0d",
            dep_cov.raw_dependencies);

        $fdisplay(fd,"RAW_Instructions,%0d",
            dep_cov.raw_instructions);

        $fdisplay(fd,"Immediate_RAW,%0d",
            dep_cov.immediate_raw);

        $fdisplay(fd,"Load_Use,%0d",
            dep_cov.load_use_dependencies);

        $fdisplay(fd,"WAW,%0d",
            dep_cov.waw_dependencies);

        $fdisplay(fd,"WAR,%0d",
            dep_cov.war_dependencies);

        $fdisplay(fd,"Zero_Source_Uses,%0d",
            dep_cov.zero_source_uses);

        $fdisplay(fd,"Zero_Write_Attempts,%0d",
            dep_cov.zero_write_attempts);

        $fdisplay(fd,"Covered_Bins,%0d",
            dep_cov.get_covered_bins());

        $fdisplay(fd,"Dependency_Coverage,%0.4f",
            dep_cov.get_coverage());

        $fdisplay(fd,"RAW_Distance_Coverage,%0.4f",
            dep_cov.raw_distance_cg.get_inst_coverage());

        $fdisplay(fd,"Source_Coverage,%0.4f",
            dep_cov.source_cg.get_inst_coverage());

        $fdisplay(fd,"Relationship_Coverage,%0.4f",
            dep_cov.relationship_cg.get_inst_coverage());

        foreach (dep_cov.distance_hits[i])
            $fdisplay(fd,"Distance_Bin_%0d,%0d",
                i,dep_cov.distance_hits[i]);

        foreach (dep_cov.source_hits[i])
            $fdisplay(fd,"Source_Bin_%0d,%0d",
                i,dep_cov.source_hits[i]);

        foreach (dep_cov.relationship_hits[i])
            $fdisplay(fd,"Relationship_Bin_%0d,%0d",
                i,dep_cov.relationship_hits[i]);

        $fdisplay(fd,"Register_Value_Checks,32");
        $fdisplay(fd,"Memory_Value_Checks,3");

        $fdisplay(fd,"Explicit_Checks,%0d",
            passed + failed);

        $fdisplay(fd,"Total_Checks,%0d",
            passed + failed +
            generic_scb.field_checks);

        $fdisplay(fd,"Passed,%0d",
            passed + generic_scb.field_passed);

        $fdisplay(fd,"Failed,%0d",
            failed + generic_scb.field_failed);

        $fclose(fd);

    endfunction

endclass

`endif
