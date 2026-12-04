`ifndef RISCV_UVM_STAGE7B_TEST_SVH
`define RISCV_UVM_STAGE7B_TEST_SVH

class riscv_uvm_stage7b_test extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage7b_test)

    riscv_scoreboard_config scb_cfg;

    riscv_generic_scoreboard generic_scb;

    riscv_memory_coverage_subscriber memory_sub;

    localparam int EXPECTED_RETIREMENTS = 46;

    localparam int EXPECTED_FIELDS = 690;

    localparam int EXPECTED_MEMORY_SAMPLES = 37;

    logic [31:0] expected_regs[0:31];


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual function void configure_env();

        super.configure_env();

        cfg.program_file =
            "../programs/hex/rv32i_memory_test.hex";

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        scb_cfg =
            riscv_scoreboard_config::
            type_id::create("scb_cfg");

        scb_cfg.program_file =
            "../programs/hex/rv32i_memory_test.hex";

        scb_cfg.expected_retirements =
            EXPECTED_RETIREMENTS;

        scb_cfg.completion_pc =
            32'h000000B4;

        scb_cfg.completion_rd = 5'd31;

        scb_cfg.completion_value = 32'd1;

        scb_cfg.expected_final_pc =
            32'h000000B8;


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


        memory_sub =
            riscv_memory_coverage_subscriber::
            type_id::create("memory_sub", this);

    endfunction


    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        env.agent.retire_ap.connect(
            memory_sub.analysis_export
        );

    endfunction


    // =========================================
    // Independent analytical register values
    // =========================================

    function void initialize_expected_registers();

        expected_regs[0]  = 32'h00000000;
        expected_regs[1]  = 32'h00000100;
        expected_regs[2]  = 32'h80FF7F01;
        expected_regs[3]  = 32'h00000001;
        expected_regs[4]  = 32'h0000007F;
        expected_regs[5]  = 32'hFFFFFFFF;
        expected_regs[6]  = 32'hFFFFFF80;
        expected_regs[7]  = 32'h00000001;
        expected_regs[8]  = 32'h0000007F;
        expected_regs[9]  = 32'h000000FF;
        expected_regs[10] = 32'h00000080;
        expected_regs[11] = 32'h00007F01;
        expected_regs[12] = 32'hFFFF80FF;
        expected_regs[13] = 32'h00007F01;
        expected_regs[14] = 32'h000080FF;
        expected_regs[15] = 32'h80FF7F01;
        expected_regs[16] = 32'h000000A5;
        expected_regs[17] = 32'h000000A5;
        expected_regs[18] = 32'h000000A5;
        expected_regs[19] = 32'h000000A5;
        expected_regs[20] = 32'h000000A5;
        expected_regs[21] = 32'hA5A5A5A5;
        expected_regs[22] = 32'h00001234;
        expected_regs[23] = 32'h00001234;
        expected_regs[24] = 32'hA5A51234;
        expected_regs[25] = 32'h00001234;
        expected_regs[26] = 32'h12341234;
        expected_regs[27] = 32'h12341234;
        expected_regs[28] = 32'h12341235;
        expected_regs[29] = 32'h12341235;
        expected_regs[30] = 32'h12341234;
        expected_regs[31] = 32'h00000001;

    endfunction


    virtual task run_phase(
        uvm_phase phase
    );

        int unsigned execution_cycles;

        logic [31:0] actual_value;


        phase.raise_objection(this);


        // =====================================
        // Configuration checks
        // =====================================

        if (!$cast(generic_scb, env.scoreboard))

            `uvm_fatal(
                "STAGE7B",
                "Generalized scoreboard override failed"
            )


        if (memory_sub == null)

            `uvm_fatal(
                "STAGE7B",
                "Memory subscriber missing"
            )


        check_result(
            generic_scb != null,
            "Scoreboard missing"
        );

        check_result(
            generic_scb.scb_cfg.is_valid(),
            "Invalid scoreboard configuration"
        );

        check_result(
            memory_sub != null,
            "Memory subscriber missing"
        );

        check_result(
            memory_sub.memory_cov != null,
            "Memory coverage object missing"
        );


        initialize_expected_registers();


        // =====================================
        // Execute memory stress program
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
        // Architectural verification
        // =====================================

        check_result(
            generic_scb.completed,
            "Memory program did not complete"
        );

        check_result(
            generic_scb.packet_count ==
                EXPECTED_RETIREMENTS,
            "Incorrect retirement count"
        );

        check_result(
            generic_scb.matched_packets ==
                EXPECTED_RETIREMENTS,
            "Incorrect matched packet count"
        );

        check_result(
            generic_scb.mismatched_packets == 0,
            "Architectural mismatch"
        );

        check_result(
            generic_scb.field_checks ==
                EXPECTED_FIELDS,
            "Incorrect field check count"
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
        // Analytical register verification
        // =====================================

        for (int r = 0; r < 32; r++) begin

            actual_value =
                generic_scb.model.read_reg(r[4:0]);

            check_result(
                actual_value === expected_regs[r],
                $sformatf(
                    "x%0d expected=%08h actual=%08h",
                    r,
                    expected_regs[r],
                    actual_value
                )
            );

            `uvm_info(
                "MEM_REG_CHECK",
                $sformatf(
                    "x%0d expected=%08h actual=%08h",
                    r,
                    expected_regs[r],
                    actual_value
                ),
                UVM_MEDIUM
            )

        end


        // =====================================
        // Analytical final memory verification
        // =====================================

        check_result(
            generic_scb.model.read_memory(
                32'h00000100, 4
            ) === 32'h12341234,
            "Incorrect final memory word at 0x100"
        );

        check_result(
            generic_scb.model.read_memory(
                32'h00000104, 4
            ) === 32'h12341234,
            "Incorrect final memory word at 0x104"
        );

        check_result(
            generic_scb.model.read_memory(
                32'h00000108, 4
            ) === 32'h12341235,
            "Incorrect final memory word at 0x108"
        );


        // =====================================
        // Enhanced memory coverage verification
        // =====================================

        check_result(
            memory_sub.received_packets ==
                EXPECTED_RETIREMENTS,
            "Memory subscriber packet count mismatch"
        );

        check_result(
            memory_sub.memory_cov.total_samples ==
                EXPECTED_MEMORY_SAMPLES,
            "Incorrect memory sample count"
        );

        check_result(
            memory_sub.memory_cov.valid_samples ==
                EXPECTED_MEMORY_SAMPLES,
            "Incorrect valid memory sample count"
        );

        check_result(
            memory_sub.memory_cov.invalid_samples == 0,
            "Invalid memory samples detected"
        );

        check_result(
            memory_sub.memory_cov.load_samples == 28,
            "Incorrect load count"
        );

        check_result(
            memory_sub.memory_cov.store_samples == 9,
            "Incorrect store count"
        );

        check_result(
            memory_sub.memory_cov
                .get_instruction_count() == 8,
            "Memory instruction coverage incomplete"
        );

        check_result(
            memory_sub.memory_cov
                .get_mask_count() == 7,
            "Memory mask coverage incomplete"
        );

        check_result(
            memory_sub.memory_cov
                .get_covered_cross_bins() == 20,
            "Legal memory cross coverage incomplete"
        );

        check_result(
            memory_sub.memory_cov
                .get_cross_coverage() >= 99.999,
            "Memory cross coverage below target"
        );

        check_result(
            memory_sub.memory_cov
                .memory_cross_cg
                .get_inst_coverage() >= 99.999,
            "Memory covergroup coverage below target"
        );

        check_result(
            memory_sub.memory_cov.coverage_complete(),
            "Memory coverage closure failed"
        );


        // =====================================
        // Individual legal cross-bin checks
        // =====================================

        for (int i = 0; i < 8; i++) begin

            for (int m = 0; m < 16; m++) begin

                if (
                    memory_sub.memory_cov.is_legal_mask(
                        riscv_mem_kind_e'(i),
                        m[3:0]
                    )
                ) begin

                    check_result(
                        memory_sub.memory_cov
                            .cross_hits[i][m] > 0,
                        $sformatf(
                            "Missing memory bin kind=%0d mask=%04b",
                            i,
                            m[3:0]
                        )
                    );

                end

            end

        end


        // =====================================
        // Existing environment checks
        // =====================================

        check_result(
            env.agent.retire_monitor.packet_count ==
                EXPECTED_RETIREMENTS,
            "Retirement monitor count mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .total_samples ==
                    EXPECTED_RETIREMENTS,
            "Instruction sample count mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .unknown_samples == 0,
            "Unknown instruction sampled"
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
                "STAGE7B",
                "UVM STAGE 7B VERIFICATION FAILED"
            )

        else

            `uvm_info(
                "STAGE7B",
                "UVM STAGE 7B VERIFICATION PASSED",
                UVM_NONE
            )


        phase.drop_objection(this);

    endtask


    function void write_results();

        int fd;

        string filename;


        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7b_D%0d.csv",
            vif.active_power_mode
        );


        fd = $fopen(filename, "w");

        if (fd == 0)

            `uvm_fatal(
                "CSV",
                "Cannot create Stage 7B results"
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

        $fdisplay(fd, "Memory_Samples,%0d",
            memory_sub.memory_cov.total_samples);

        $fdisplay(fd, "Valid_Memory_Samples,%0d",
            memory_sub.memory_cov.valid_samples);

        $fdisplay(fd, "Invalid_Memory_Samples,%0d",
            memory_sub.memory_cov.invalid_samples);

        $fdisplay(fd, "Load_Samples,%0d",
            memory_sub.memory_cov.load_samples);

        $fdisplay(fd, "Store_Samples,%0d",
            memory_sub.memory_cov.store_samples);

        $fdisplay(fd, "Memory_Instructions,%0d",
            memory_sub.memory_cov
                .get_instruction_count());

        $fdisplay(fd, "Memory_Masks,%0d",
            memory_sub.memory_cov
                .get_mask_count());

        $fdisplay(fd, "Legal_Cross_Bins,%0d",
            memory_sub.memory_cov
                .get_covered_cross_bins());

        $fdisplay(fd, "Memory_Cross_Coverage,%0.2f",
            memory_sub.memory_cov
                .get_cross_coverage());

        $fdisplay(fd, "Memory_Covergroup_Coverage,%0.2f",
            memory_sub.memory_cov.memory_cross_cg
                .get_inst_coverage());

        $fdisplay(fd, "Register_Value_Checks,32");

        $fdisplay(fd, "Memory_Value_Checks,3");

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

        $display(" UVM STAGE 7B RESULTS");

        $display("================================");

        $display("Power mode      : %0d",
            vif.active_power_mode);

        $display("Retirements     : %0d",
            generic_scb.packet_count);

        $display("Memory samples  : %0d",
            memory_sub.memory_cov.total_samples);

        $display("Cross coverage  : %0.2f%%",
            memory_sub.memory_cov
                .get_cross_coverage());

        $display("Field checks    : %0d",
            generic_scb.field_checks);

        $display("Explicit checks : %0d",
            passed + failed);

        $display("Total checks    : %0d",
            generic_scb.field_checks +
            passed + failed);

        $display("Passed          : %0d",
            generic_scb.field_passed + passed);

        $display("Failed          : %0d",
            generic_scb.field_failed + failed);

    endfunction

endclass

`endif
