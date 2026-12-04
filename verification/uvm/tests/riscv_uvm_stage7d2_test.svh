`ifndef RISCV_UVM_STAGE7D2_TEST_SVH
`define RISCV_UVM_STAGE7D2_TEST_SVH

class riscv_uvm_stage7d2_test
    extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage7d2_test)

    localparam int EXPECTED_RETIREMENTS = 253;

    localparam int EXPECTED_FIELDS = 3795;

    riscv_random_power_sequence power_seq;

    int unsigned seed = 2026;

    int unsigned drain_cycles = 0;


    function new(
        string name = "riscv_uvm_stage7d2_test",
        uvm_component parent = null
    );

        super.new(name, parent);

    endfunction


    // =====================================
    // Main verification
    // =====================================

    virtual task run_phase(uvm_phase phase);

        phase.raise_objection(this);


        if ($value$plusargs("POWER_SEED=%d", seed))

            `uvm_info(
                "STAGE7D2",
                $sformatf("Power seed=%0d", seed),
                UVM_LOW
            )


        // Initial reset only.

        reset_processor(5);


        power_seq =
            riscv_random_power_sequence::
            type_id::create("power_seq");


        power_seq.seed = seed;

        power_seq.num_operations = 100;

        power_seq.stop_on_completion = 1;

        power_seq.scoreboard = env.scoreboard;


        // Execute randomized power operations.

        power_seq.start(env.agent.sequencer);


        // Complete remaining instructions if
        // the randomized sequence ends early.

        while (!env.scoreboard.completed &&
               drain_cycles < 2000) begin

            run_processor(1);

            drain_cycles++;

        end


        halt_processor(5);


        // =================================
        // Sequence checks: 10
        // =================================

        check_result(
            power_seq.generated_operations > 0,
            "No randomized operations generated"
        );

        check_result(
            power_seq.executed_operations ==
            power_seq.generated_operations,
            "Operation accounting mismatch"
        );

        check_result(
            power_seq.executed_operations <= 100,
            "Operation limit exceeded"
        );

        check_result(
            power_seq.accounting_valid(),
            "Sequence accounting invalid"
        );

        check_result(
            power_seq.get_operation_bins() == 3,
            "Operation coverage incomplete"
        );

        check_result(
            power_seq.get_transition_bins() > 0,
            "No operation transitions observed"
        );

        check_result(
            power_seq.executed_cycles > 0,
            "No cycles executed"
        );

        check_result(
            power_seq.executed_cycles <=
            power_seq.requested_cycles,
            "Executed cycle count exceeded request"
        );

        check_result(
            power_seq.driver_transactions >=
            power_seq.executed_operations,
            "Driver transaction accounting invalid"
        );

        check_result(
            power_seq.truncated_operations <= 1,
            "Unexpected operation truncation"
        );


        // =================================
        // Architectural checks: 11
        // =================================

        check_result(
            env.scoreboard.completed,
            "Program did not complete"
        );

        check_result(
            env.scoreboard.packet_count ==
            EXPECTED_RETIREMENTS,
            "Retirement count mismatch"
        );

        check_result(
            env.scoreboard.matched_packets ==
            EXPECTED_RETIREMENTS,
            "Matched packet count mismatch"
        );

        check_result(
            env.scoreboard.mismatched_packets == 0,
            "Architectural packet mismatch"
        );

        check_result(
            env.scoreboard.field_checks ==
            EXPECTED_FIELDS,
            "Field comparison count mismatch"
        );

        check_result(
            env.scoreboard.field_passed ==
            EXPECTED_FIELDS,
            "Passed field count mismatch"
        );

        check_result(
            env.scoreboard.field_failed == 0,
            "Architectural field mismatch"
        );

        check_result(
            env.scoreboard.final_state_ok(),
            "Incorrect final architectural state"
        );

        check_result(
            vif.instruction_count ==
            EXPECTED_RETIREMENTS,
            "DUT instruction count mismatch"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "Unexpected processor fault"
        );

        check_result(
            vif.halted === 1'b1,
            "Processor did not halt"
        );


        // =================================
        // Monitor and coverage checks: 7
        // =================================

        check_result(
            env.agent.retire_monitor.packet_count ==
            EXPECTED_RETIREMENTS,
            "Retirement monitor count mismatch"
        );

        check_result(
            env.coverage_collector.instruction_cov.
            get_unique_count() == 37,
            "Instruction coverage incomplete"
        );

        check_result(
            env.coverage_collector.instruction_cov.
            unknown_samples == 0,
            "Unknown instruction observed"
        );

        check_result(
            env.coverage_collector.power_cov.
            get_state_count() == 3,
            "Power-state coverage incomplete"
        );

        check_result(
            env.coverage_collector.power_cov.
            invalid_samples == 0,
            "Invalid power sample"
        );

        check_result(
            env.coverage_collector.power_cov.
            halt_events > 0,
            "No halt events observed"
        );

        check_result(
            env.coverage_collector.power_cov.
            resume_events > 0,
            "No resume events observed"
        );


        // Save evidence.

        power_seq.save_history(
            $sformatf(
                "../reports/uvm/results/uvm_stage7d2_D%0d_history.csv",
                vif.active_power_mode
            )
        );


        write_results();


        if (failed != 0 ||
            env.scoreboard.field_failed != 0)

            `uvm_fatal(
                "STAGE7D2",
                "UVM STAGE 7D.2 VERIFICATION FAILED"
            )


        `uvm_info(
            "STAGE7D2",
            "UVM STAGE 7D.2 VERIFICATION PASSED",
            UVM_LOW
        )


        phase.drop_objection(this);

    endtask


    // =====================================
    // Save verification results
    // =====================================

    function void write_results();

        int fd;

        fd = $fopen(
            $sformatf(
                "../reports/uvm/results/uvm_stage7d2_D%0d.csv",
                vif.active_power_mode
            ),
            "w"
        );


        if (fd == 0)

            `uvm_fatal(
                "STAGE7D2",
                "Cannot create results CSV"
            )


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd, "Seed,%0d", seed);

        $fdisplay(fd, "Random_Operations,%0d",
            power_seq.executed_operations);

        $fdisplay(fd, "Driver_Transactions,%0d",
            power_seq.driver_transactions);

        $fdisplay(fd, "Run_Operations,%0d",
            power_seq.operation_hits[0]);

        $fdisplay(fd, "Halt_Operations,%0d",
            power_seq.operation_hits[1]);

        $fdisplay(fd, "Bypass_Operations,%0d",
            power_seq.operation_hits[2]);

        $fdisplay(fd, "Requested_Cycles,%0d",
            power_seq.requested_cycles);

        $fdisplay(fd, "Executed_Cycles,%0d",
            power_seq.executed_cycles);

        $fdisplay(fd, "Truncated_Operations,%0d",
            power_seq.truncated_operations);

        $fdisplay(fd, "Drain_Cycles,%0d",
            drain_cycles);

        $fdisplay(fd, "Operation_Bins,%0d",
            power_seq.get_operation_bins());

        $fdisplay(fd, "Transition_Bins,%0d",
            power_seq.get_transition_bins());

        $fdisplay(fd, "Retirement_Packets,%0d",
            env.scoreboard.packet_count);

        $fdisplay(fd, "Matched_Packets,%0d",
            env.scoreboard.matched_packets);

        $fdisplay(fd, "Mismatched_Packets,%0d",
            env.scoreboard.mismatched_packets);

        $fdisplay(fd, "Field_Checks,%0d",
            env.scoreboard.field_checks);

        $fdisplay(fd, "Field_Passed,%0d",
            env.scoreboard.field_passed);

        $fdisplay(fd, "Field_Failed,%0d",
            env.scoreboard.field_failed);

        $fdisplay(fd, "Explicit_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Total_Checks,%0d",
            passed + failed +
            env.scoreboard.field_checks);

        $fdisplay(fd, "Passed,%0d",
            passed +
            env.scoreboard.field_passed);

        $fdisplay(fd, "Failed,%0d",
            failed +
            env.scoreboard.field_failed);


        for (int i = 0; i < 3; i++)

            for (int j = 0; j < 3; j++)

                $fdisplay(
                    fd,
                    "Transition_%0d_%0d,%0d",
                    i, j,
                    power_seq.transition_hits[i][j]
                );


        $fclose(fd);

    endfunction

endclass

`endif
