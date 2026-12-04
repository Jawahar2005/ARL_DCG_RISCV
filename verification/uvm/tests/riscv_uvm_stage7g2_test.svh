`ifndef RISCV_UVM_STAGE7G2_TEST_SVH
`define RISCV_UVM_STAGE7G2_TEST_SVH

class riscv_uvm_stage7g2_test
    extends riscv_uvm_stage7f3_test;

    `uvm_component_utils(riscv_uvm_stage7g2_test)

    riscv_random_power_sequence power_seq;

    riscv_power_protocol_subscriber protocol_sub;

    int unsigned power_seed = 9026;

    int unsigned random_operations = 100;

    int unsigned drain_cycles = 0;

    int unsigned base_checks = 0;

    localparam int MAX_DRAIN_CYCLES = 5000;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name,parent);

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        if (!$value$plusargs(
            "POWER_SEED=%d",power_seed
        ))
            power_seed = program_seed + 7000;

        if ($value$plusargs(
            "POWER_OPERATIONS=%d",random_operations
        )) begin

            `uvm_info(
                "COMBINED_STRESS",
                $sformatf(
                    "Random operations=%0d",
                    random_operations
                ),
                UVM_LOW
            )

        end

        if (random_operations == 0 ||
            random_operations > 100)
            `uvm_fatal(
                "COMBINED_STRESS",
                "POWER_OPERATIONS must be 1 to 100"
            )

        protocol_sub =
            riscv_power_protocol_subscriber::
            type_id::create("protocol_sub",this);

    endfunction


    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        env.agent.power_ap.connect(
            protocol_sub.analysis_export
        );

    endfunction


    // =====================================
    // Combined random execution
    // =====================================

    virtual task run_phase(uvm_phase phase);

        phase.raise_objection(this);

        if (!$cast(generic_scb,env.scoreboard))
            `uvm_fatal(
                "COMBINED_STRESS",
                "Generic scoreboard override failed"
            )

        verify_configuration();

        if (failed != 0)
            `uvm_fatal(
                "COMBINED_STRESS",
                "Configuration verification failed"
            )

        reset_processor(5);

        // Guarantee stable HALT and BYPASS
        // samples before randomized stress.

        halt_processor(5);

        bypass_processor(5);

        halt_processor(5);

        power_seq =
            riscv_random_power_sequence::
            type_id::create("power_seq");

        power_seq.seed = power_seed;

        power_seq.num_operations =
            random_operations;

        power_seq.stop_on_completion = 1;

        power_seq.scoreboard = generic_scb;

        `uvm_info(
            "COMBINED_STRESS",
            $sformatf(
                "Program seed=%0d Power seed=%0d Mode=D%0d",
                program_seed,
                power_seed,
                vif.active_power_mode
            ),
            UVM_NONE
        )

        power_seq.start(env.agent.sequencer);

        #1ps;

        // Finish the program if random operations
        // end before the completion marker.

        while (!generic_scb.completed &&
               drain_cycles < MAX_DRAIN_CYCLES) begin

            run_processor(1);

            drain_cycles++;

            if (vif.fault_halted === 1'b1)
                break;

        end

        halt_processor(5);

        // Used by inherited DUT status checks.
        // Here run_cycles denotes drain cycles.

        run_cycles = drain_cycles;

        // Reuse Stage 7F.2 checks.

        verify_architecture();

        verify_dut_status();

        verify_coverage();

        verify_monitors();

        // Reuse Stage 7F.3 checks.

        verify_execution();

        base_checks = passed + failed;

        // Additional combined stress checks.

        verify_combined_stress();

        write_combined_results();

        if (failed != 0 ||
            generic_scb.field_failed != 0 ||
            protocol_sub.failed != 0)

            `uvm_fatal(
                "COMBINED_STRESS",
                "UVM STAGE 7G.2 VERIFICATION FAILED"
            )

        `uvm_info(
            "COMBINED_STRESS",
            "UVM STAGE 7G.2 VERIFICATION PASSED",
            UVM_NONE
        )

        phase.drop_objection(this);

    endtask


    // =====================================
    // Additional checks: 20
    // =====================================

    function void verify_combined_stress();

        // Random sequence checks: 6

        check_result(
            power_seq.accounting_valid(),
            "Random sequence accounting failed"
        );

        check_result(
            power_seq.operation_hits[0] > 0,
            "No randomized RUN operations"
        );

        check_result(
            power_seq.operation_hits[1] > 0,
            "No randomized HALT operations"
        );

        check_result(
            power_seq.operation_hits[2] > 0,
            "No randomized BYPASS operations"
        );

        check_result(
            generic_scb.completed,
            "Program did not complete"
        );

        check_result(
            drain_cycles < MAX_DRAIN_CYCLES,
            "Drain execution timeout"
        );


        // Protocol checks: 12

        check_result(
            protocol_sub.total_samples > 0,
            "No protocol samples"
        );

        check_result(
            protocol_sub.failed == 0,
            "Power protocol failure"
        );

        check_result(
            protocol_sub.stable_halt_samples > 0,
            "No stable HALT samples"
        );

        check_result(
            protocol_sub.stable_bypass_samples > 0,
            "No stable BYPASS samples"
        );

        check_result(
            protocol_sub.run_samples > 0,
            "No RUN samples"
        );

        check_result(
            protocol_sub.total_samples ==
                env.agent.power_monitor.packet_count,
            "Protocol monitor sample mismatch"
        );

        check_result(
            protocol_sub.halt_possible_edges ==
                4 * protocol_sub.stable_halt_samples,
            "HALT edge accounting mismatch"
        );

        check_result(
            protocol_sub.halt_possible_edges ==
                protocol_sub.halt_actual_edges +
                protocol_sub.halt_suppressed_edges,
            "HALT edge conservation failure"
        );

        if (vif.active_power_mode == 0)

            check_result(
                protocol_sub.get_halt_suppression()
                    < 0.001,
                "Unexpected D0 HALT suppression"
            );

        else

            check_result(
                protocol_sub.get_halt_suppression()
                    >= 99.999,
                "Gated HALT suppression incomplete"
            );

        check_result(
            protocol_sub.bypass_possible_edges ==
                4 * protocol_sub.stable_bypass_samples,
            "BYPASS edge accounting mismatch"
        );

        check_result(
            protocol_sub.bypass_actual_edges ==
                protocol_sub.bypass_possible_edges,
            "BYPASS clock delivery failure"
        );

        check_result(
            protocol_sub.get_bypass_delivery()
                >= 99.999,
            "BYPASS delivery below target"
        );


        // Global counter checks: 2

        check_result(
            vif.possible_bank_edges ==
                vif.actual_bank_edges +
                vif.suppressed_bank_edges,
            "Bank edge conservation failure"
        );

        check_result(
            vif.possible_bit_edges ==
                vif.actual_bit_edges +
                vif.suppressed_bit_edges,
            "Bit edge conservation failure"
        );

    endfunction


    // =====================================
    // Combined stress reporting
    // =====================================

    function void write_combined_results();

        int fd;

        string filename;
        string key;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage7g2_seed%0d_D%0d.csv",
            program_seed,
            vif.active_power_mode
        );

        fd = $fopen(filename,"w");

        if (fd == 0)
            `uvm_fatal(
                "COMBINED_STRESS",
                "Cannot create combined stress CSV"
            )

        $fdisplay(fd,"Metric,Value");

        $fdisplay(fd,"Seed,%0d",program_seed);

        $fdisplay(fd,"Power_Seed,%0d",power_seed);

        $fdisplay(fd,"Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd,"Random_Operations,%0d",
            random_operations);

        $fdisplay(fd,"RUN_Operations,%0d",
            power_seq.operation_hits[0]);

        $fdisplay(fd,"HALT_Operations,%0d",
            power_seq.operation_hits[1]);

        $fdisplay(fd,"BYPASS_Operations,%0d",
            power_seq.operation_hits[2]);

        $fdisplay(fd,"Drain_Cycles,%0d",
            drain_cycles);

        $fdisplay(fd,"Expected_Retirements,%0d",
            random_cfg.expected_retirements);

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

        $fdisplay(fd,"Instruction_Kinds,%0d",
            execution_sub.get_unique_count());

        $fdisplay(fd,"Instruction_Coverage,%0.4f",
            execution_sub.get_instruction_coverage());

        $fdisplay(fd,"Execution_Event_Coverage,%0.4f",
            execution_sub.execution_event_cg.
                get_inst_coverage());

        $fdisplay(fd,"Invalid_Samples,%0d",
            execution_sub.invalid_samples);

        $fdisplay(fd,"Branch_Taken,%0d",
            execution_sub.branch_taken);

        $fdisplay(fd,"Branch_Not_Taken,%0d",
            execution_sub.branch_not_taken);

        $fdisplay(fd,"Loads,%0d",
            execution_sub.loads);

        $fdisplay(fd,"Stores,%0d",
            execution_sub.stores);

        $fdisplay(fd,"Jumps,%0d",
            execution_sub.jumps);

        $fdisplay(fd,"Distribution_Passed,%0d",
            distribution_passed);

        $fdisplay(fd,"Distribution_Failed,%0d",
            distribution_failed);

        $fdisplay(fd,"Power_Samples,%0d",
            protocol_sub.total_samples);

        $fdisplay(fd,"Stable_Halt_Samples,%0d",
            protocol_sub.stable_halt_samples);

        $fdisplay(fd,"Stable_Bypass_Samples,%0d",
            protocol_sub.stable_bypass_samples);

        $fdisplay(fd,"RUN_Samples,%0d",
            protocol_sub.run_samples);

        $fdisplay(fd,"Halt_Possible_Edges,%0d",
            protocol_sub.halt_possible_edges);

        $fdisplay(fd,"Halt_Actual_Edges,%0d",
            protocol_sub.halt_actual_edges);

        $fdisplay(fd,"Halt_Suppressed_Edges,%0d",
            protocol_sub.halt_suppressed_edges);

        $fdisplay(fd,"Halt_Suppression,%0.4f",
            protocol_sub.get_halt_suppression());

        $fdisplay(fd,"Bypass_Possible_Edges,%0d",
            protocol_sub.bypass_possible_edges);

        $fdisplay(fd,"Bypass_Actual_Edges,%0d",
            protocol_sub.bypass_actual_edges);

        $fdisplay(fd,"Bypass_Delivery,%0.4f",
            protocol_sub.get_bypass_delivery());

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

        $fdisplay(fd,"Completed,%0d",
            generic_scb.completed);

        $fdisplay(fd,"DUT_Fault,%0d",
            vif.fault_halted);

        $fdisplay(fd,"Reference_Fault,%0d",
            generic_scb.model.faulted);

        $fdisplay(fd,"Instruction_Count,%0d",
            vif.instruction_count);

        $fdisplay(fd,"Base_Checks,%0d",
            base_checks);

        $fdisplay(fd,"Explicit_Checks,%0d",
            passed+failed);

        $fdisplay(fd,"Protocol_Checks,%0d",
            protocol_sub.passed+
            protocol_sub.failed);

        $fdisplay(fd,"Protocol_Passed,%0d",
            protocol_sub.passed);

        $fdisplay(fd,"Protocol_Failed,%0d",
            protocol_sub.failed);

        $fdisplay(fd,"Total_Checks,%0d",
            passed+failed+
            generic_scb.field_checks+
            protocol_sub.passed+
            protocol_sub.failed);

        $fdisplay(fd,"Passed,%0d",
            passed+
            generic_scb.field_passed+
            protocol_sub.passed);

        $fdisplay(fd,"Failed,%0d",
            failed+
            generic_scb.field_failed+
            protocol_sub.failed);

        foreach (execution_sub.instruction_names[i]) begin

            key = execution_sub.instruction_names[i];

            $fdisplay(fd,"%s,%0d",
                key,
                execution_sub.instruction_hits[key]);

        end

        $fclose(fd);

    endfunction

endclass

`endif
