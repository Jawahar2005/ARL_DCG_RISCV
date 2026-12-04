`ifndef RISCV_UVM_STAGE6_TEST_SVH
`define RISCV_UVM_STAGE6_TEST_SVH

class riscv_uvm_stage6_test extends riscv_base_test;

    `uvm_component_utils(riscv_uvm_stage6_test)

    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual task run_phase(
        uvm_phase phase
    );

        int unsigned resume_cycles;

        logic [63:0] retired_before_halt;

        phase.raise_objection(this);


        // Environment construction checks

        check_result(
            env != null,
            "Environment missing"
        );

        check_result(
            env.cfg != null,
            "Environment configuration missing"
        );

        check_result(
            env.cfg.is_valid(),
            "Invalid environment configuration"
        );

        check_result(
            env.agent != null,
            "Agent missing"
        );

        check_result(
            env.agent.sequencer != null,
            "Sequencer missing"
        );

        check_result(
            env.agent.driver != null,
            "Driver missing"
        );

        check_result(
            env.agent.retire_monitor != null,
            "Retirement monitor missing"
        );

        check_result(
            env.agent.power_monitor != null,
            "Power monitor missing"
        );

        check_result(
            env.scoreboard != null,
            "Scoreboard missing"
        );

        check_result(
            env.coverage_collector != null,
            "Coverage collector missing"
        );


        if (failed != 0)

            `uvm_fatal(
                "ENV_STRUCTURE",
                "Environment construction failed"
            )


        // Execute directed workload

        reset_processor(5);

        run_processor(100);

        retired_before_halt =
            vif.instruction_count;

        check_result(
            retired_before_halt > 0,
            "Processor did not execute"
        );


        halt_processor(10);

        check_result(
            vif.halted === 1'b1,
            "Processor did not halt"
        );

        check_result(
            vif.instruction_count ==
                retired_before_halt,
            "Retirement occurred during halt"
        );


        bypass_processor(8);

        check_result(
            vif.instruction_count ==
                retired_before_halt,
            "Retirement occurred during bypass"
        );


        halt_processor(5);


        resume_cycles = 0;

        while (
            !env.scoreboard.completed &&
            resume_cycles < 1000
        ) begin

            run_processor(1);

            resume_cycles++;

        end


        halt_processor(5);


        // Architectural checks

        check_result(
            env.scoreboard.completed,
            "Program completion missing"
        );

        check_result(
            env.scoreboard.packet_count == 253,
            "Incorrect retirement packet count"
        );

        check_result(
            env.scoreboard.matched_packets == 253,
            "Incorrect matched packet count"
        );

        check_result(
            env.scoreboard.mismatched_packets == 0,
            "Architectural mismatch"
        );

        check_result(
            env.scoreboard.field_checks == 3795,
            "Incorrect architectural field count"
        );

        check_result(
            env.scoreboard.field_failed == 0,
            "Architectural field failure"
        );

        check_result(
            env.scoreboard.final_state_ok(),
            "Incorrect final architectural state"
        );

        check_result(
            vif.instruction_count == 253,
            "Incorrect instruction count"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "Unexpected processor fault"
        );

        check_result(
            vif.halted === 1'b1,
            "Final halt failed"
        );


        // Monitor and analysis port checks

        check_result(
            env.agent.retire_monitor.packet_count ==
                env.scoreboard.packet_count,
            "Retirement scoreboard connection failure"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .total_samples ==
            env.agent.retire_monitor.packet_count,
            "Instruction coverage connection failure"
        );

        check_result(
            env.coverage_collector.power_cov
                .total_samples ==
            env.agent.power_monitor.packet_count,
            "Power coverage connection failure"
        );


        // Functional coverage checks

        check_result(
            env.coverage_collector.instruction_cov
                .get_unique_count() == 37,
            "Incomplete instruction coverage"
        );

        check_result(
            env.coverage_collector.instruction_cov
                .unknown_samples == 0,
            "Unknown instruction sampled"
        );

        check_result(
            env.coverage_collector.power_cov
                .get_state_count() == 3,
            "Incomplete operating state coverage"
        );

        check_result(
            env.coverage_collector.power_cov
                .invalid_samples == 0,
            "Invalid power samples"
        );

        check_result(
            env.coverage_collector.power_cov
                .activity_samples > 0,
            "Clock activity not observed"
        );

        check_result(
            env.coverage_collector.power_cov
                .halt_events > 0,
            "Halt transition not observed"
        );

        check_result(
            env.coverage_collector.power_cov
                .resume_events > 0,
            "Resume transition not observed"
        );


        write_results();


        if (failed != 0 ||
            env.scoreboard.field_failed != 0)

            `uvm_fatal(
                "STAGE6",
                "UVM STAGE 6 VERIFICATION FAILED"
            )

        else

            `uvm_info(
                "STAGE6",
                "UVM STAGE 6 VERIFICATION PASSED",
                UVM_NONE
            )


        phase.drop_objection(this);

    endtask


    function void write_results();

        int fd;

        string filename;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage6_D%0d.csv",
            vif.active_power_mode
        );

        fd = $fopen(filename, "w");

        if (fd == 0)

            `uvm_fatal(
                "CSV",
                "Cannot create Stage 6 results"
            )


        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Power_Mode,%0d",
            vif.active_power_mode);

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

        $fdisplay(fd, "Unique_Instructions,%0d",
            env.coverage_collector.instruction_cov
                .get_unique_count());

        $fdisplay(fd, "Instruction_Coverage,%0.2f",
            env.coverage_collector.instruction_cov
                .get_instruction_coverage());

        $fdisplay(fd, "Power_Samples,%0d",
            env.coverage_collector.power_cov
                .total_samples);

        $fdisplay(fd, "Operating_States,%0d",
            env.coverage_collector.power_cov
                .get_state_count());

        $fdisplay(fd, "Environment_Checks,%0d",
            passed + failed);

        $fdisplay(fd, "Total_Checks,%0d",
            env.scoreboard.field_checks +
            passed + failed);

        $fdisplay(fd, "Passed,%0d",
            env.scoreboard.field_passed +
            passed);

        $fdisplay(fd, "Failed,%0d",
            env.scoreboard.field_failed +
            failed);

        $fclose(fd);


        $display("================================");
        $display(" UVM STAGE 6 RESULTS");
        $display("================================");

        $display("Power mode         : %0d",
            vif.active_power_mode);

        $display("Architectural checks: %0d",
            env.scoreboard.field_checks);

        $display("Environment checks : %0d",
            passed + failed);

        $display("Total checks       : %0d",
            env.scoreboard.field_checks +
            passed + failed);

        $display("Passed             : %0d",
            env.scoreboard.field_passed +
            passed);

        $display("Failed             : %0d",
            env.scoreboard.field_failed +
            failed);

    endfunction

endclass

`endif
