`ifndef RISCV_UVM_STAGE5_TEST_SVH
`define RISCV_UVM_STAGE5_TEST_SVH

class riscv_uvm_stage5_test extends riscv_uvm_stage4_test;

    `uvm_component_utils(riscv_uvm_stage5_test)

    riscv_coverage_collector coverage_collector;

    int unsigned cov_passed = 0;
    int unsigned cov_failed = 0;

    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        coverage_collector =
            riscv_coverage_collector::type_id::create(
                "coverage_collector",
                this
            );

    endfunction


    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        agent.retire_ap.connect(
            coverage_collector.retire_imp
        );

        agent.power_ap.connect(
            coverage_collector.power_imp
        );

    endfunction


    function void check_coverage(
        logic condition,
        string message
    );

        if (condition === 1'b1)

            cov_passed++;

        else begin

            cov_failed++;

            `uvm_error("COV_CHECK", message)

        end

    endfunction


    virtual task run_phase(
        uvm_phase phase
    );

        riscv_reset_sequence reset_seq;
        riscv_run_sequence run_seq;
        riscv_halt_sequence halt_seq;
        riscv_bypass_sequence bypass_seq;

        int unsigned resume_cycles;
        logic [63:0] retired_before_halt;

        phase.raise_objection(this);

        reset_seq =
            riscv_reset_sequence::type_id::create(
                "reset_seq"
            );

        run_seq =
            riscv_run_sequence::type_id::create(
                "run_seq"
            );

        halt_seq =
            riscv_halt_sequence::type_id::create(
                "halt_seq"
            );

        bypass_seq =
            riscv_bypass_sequence::type_id::create(
                "bypass_seq"
            );


        // Reset processor

        reset_seq.reset_cycles = 5;

        reset_seq.start(agent.sequencer);


        // Initial execution

        run_seq.run_cycles = 100;

        run_seq.start(agent.sequencer);

        #1ps;

        retired_before_halt =
            vif.instruction_count;

        check_coverage(
            retired_before_halt > 0,
            "No instructions retired before halt"
        );


        // Halt processor

        halt_seq.halt_cycles = 10;

        halt_seq.start(agent.sequencer);

        #1ps;

        check_coverage(
            vif.instruction_count ==
                retired_before_halt,
            "Retirement occurred during halt"
        );

        check_coverage(
            vif.halted === 1'b1,
            "Processor did not halt"
        );


        // Test bypass while halted

        bypass_seq.bypass_cycles = 8;

        bypass_seq.start(agent.sequencer);

        #1ps;

        check_coverage(
            vif.instruction_count ==
                retired_before_halt,
            "Retirement occurred during bypass"
        );


        // Return to halt

        halt_seq.halt_cycles = 5;

        halt_seq.start(agent.sequencer);


        // Resume program execution

        resume_cycles = 0;

        run_seq.run_cycles = 1;

        while (
            !scoreboard.completed &&
            resume_cycles < 1000
        ) begin

            run_seq.start(agent.sequencer);

            #1ps;

            resume_cycles++;

        end


        // Final halt

        halt_seq.halt_cycles = 5;

        halt_seq.start(agent.sequencer);

        #1ps;


        // Architectural verification

        check_coverage(
            scoreboard.completed,
            "Program completion marker missing"
        );

        check_coverage(
            scoreboard.packet_count == 253,
            "Incorrect retirement packet count"
        );

        check_coverage(
            scoreboard.matched_packets == 253,
            "Incorrect matched packet count"
        );

        check_coverage(
            scoreboard.mismatched_packets == 0,
            "Architectural mismatch detected"
        );

        check_coverage(
            scoreboard.field_checks == 3795,
            "Incorrect scoreboard field count"
        );

        check_coverage(
            scoreboard.field_failed == 0,
            "Scoreboard field comparison failed"
        );

        check_coverage(
            scoreboard.final_state_ok(),
            "Incorrect final architectural state"
        );

        check_coverage(
            vif.fault_halted === 1'b0,
            "Unexpected processor fault"
        );

        check_coverage(
            vif.instruction_count == 253,
            "Incorrect instruction counter"
        );

        check_coverage(
            vif.halted === 1'b1,
            "Final halt failed"
        );


        // Instruction coverage verification

        check_coverage(
            coverage_collector.instruction_cov
                .total_samples == 253,
            "Incorrect instruction sample count"
        );

        check_coverage(
            coverage_collector.instruction_cov
                .get_unique_count() == 37,
            "Instruction coverage incomplete"
        );

        check_coverage(
            coverage_collector.instruction_cov
                .unknown_samples == 0,
            "Unknown instruction sampled"
        );


        // Power coverage verification

        check_coverage(
            coverage_collector.power_cov
                .get_state_count() == 3,
            "Operating state coverage incomplete"
        );

        check_coverage(
            coverage_collector.power_cov
                .invalid_samples == 0,
            "Invalid power sample detected"
        );

        check_coverage(
            coverage_collector.power_cov
                .resume_events > 0,
            "Resume event not covered"
        );

        check_coverage(
            coverage_collector.power_cov
                .halt_events > 0,
            "Halt event not covered"
        );

        check_coverage(
            coverage_collector.power_cov
                .activity_samples > 0,
            "Clock activity not sampled"
        );

        check_coverage(
            coverage_collector.power_cov
                .total_samples ==
            agent.power_monitor.packet_count,
            "Power monitor sample count mismatch"
        );

        check_coverage(
            coverage_collector.instruction_cov
                .total_samples ==
            agent.retire_monitor.packet_count,
            "Retirement monitor sample count mismatch"
        );


        write_coverage_results();

        if (cov_failed != 0)

            `uvm_fatal(
                "STAGE5",
                "UVM STAGE 5 VERIFICATION FAILED"
            )

        else

            `uvm_info(
                "STAGE5",
                "UVM STAGE 5 VERIFICATION PASSED",
                UVM_NONE
            )

        phase.drop_objection(this);

    endtask


    function void write_coverage_results();

        int fd;
        string filename;

        filename = $sformatf(
            "../reports/uvm/results/uvm_stage5_D%0d.csv",
            vif.active_power_mode
        );

        fd = $fopen(filename, "w");

        if (fd == 0)

            `uvm_fatal(
                "CSV",
                "Cannot create Stage 5 results"
            )

        $fdisplay(fd, "Metric,Value");

        $fdisplay(fd, "Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(fd, "Retirement_Packets,%0d",
            scoreboard.packet_count);

        $fdisplay(fd, "Matched_Packets,%0d",
            scoreboard.matched_packets);

        $fdisplay(fd, "Field_Checks,%0d",
            scoreboard.field_checks);

        $fdisplay(fd, "Field_Failed,%0d",
            scoreboard.field_failed);

        $fdisplay(fd, "Instruction_Samples,%0d",
            coverage_collector.instruction_cov
                .total_samples);

        $fdisplay(fd, "Unique_Instructions,%0d",
            coverage_collector.instruction_cov
                .get_unique_count());

        $fdisplay(fd, "Instruction_Coverage,%0.2f",
            coverage_collector.instruction_cov
                .get_instruction_coverage());

        $fdisplay(fd, "Unknown_Instructions,%0d",
            coverage_collector.instruction_cov
                .unknown_samples);

        $fdisplay(fd, "Branch_Coverage,%0.2f",
            coverage_collector.instruction_cov
                .branch_cg.get_inst_coverage());

        $fdisplay(fd, "Register_Coverage,%0.2f",
            coverage_collector.instruction_cov
                .register_cg.get_inst_coverage());

        $fdisplay(fd, "Memory_Coverage,%0.2f",
            coverage_collector.instruction_cov
                .memory_cg.get_inst_coverage());

        $fdisplay(fd, "Power_Samples,%0d",
            coverage_collector.power_cov
                .total_samples);

        $fdisplay(fd, "Activity_Samples,%0d",
            coverage_collector.power_cov
                .activity_samples);

        $fdisplay(fd, "Operating_States,%0d",
            coverage_collector.power_cov
                .get_state_count());

        $fdisplay(fd, "Halt_Events,%0d",
            coverage_collector.power_cov
                .halt_events);

        $fdisplay(fd, "Resume_Events,%0d",
            coverage_collector.power_cov
                .resume_events);

        $fdisplay(fd, "Coverage_Checks,%0d",
            cov_passed + cov_failed);

        $fdisplay(fd, "Total_Checks,%0d",
            scoreboard.field_checks +
            cov_passed + cov_failed);

        $fdisplay(fd, "Passed,%0d",
            scoreboard.field_passed +
            cov_passed);

        $fdisplay(fd, "Failed,%0d",
            scoreboard.field_failed +
            cov_failed);

        $fclose(fd);

        $display("================================");
        $display(" UVM STAGE 5 RESULTS");
        $display("================================");

        $display("Power mode       : %0d",
            vif.active_power_mode);

        $display("Field checks     : %0d",
            scoreboard.field_checks);

        $display("Coverage checks  : %0d",
            cov_passed + cov_failed);

        $display("Total checks     : %0d",
            scoreboard.field_checks +
            cov_passed + cov_failed);

        $display("Passed           : %0d",
            scoreboard.field_passed +
            cov_passed);

        $display("Failed           : %0d",
            scoreboard.field_failed +
            cov_failed);

    endfunction

endclass

`endif
