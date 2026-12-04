`ifndef RISCV_UVM_STAGE4_TEST_SVH
`define RISCV_UVM_STAGE4_TEST_SVH

class riscv_uvm_stage4_test extends uvm_test;

    `uvm_component_utils(riscv_uvm_stage4_test)

    virtual riscv_uvm_if vif;

    riscv_agent_config cfg;
    riscv_agent agent;
    riscv_scoreboard scoreboard;

    int unsigned passed = 0;
    int unsigned failed = 0;

    int csv_fd;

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

        if (!uvm_config_db#(virtual riscv_uvm_if)::get(
            this, "", "vif", vif
        ))
            `uvm_fatal("STAGE4_CFG", "Interface missing")

        cfg = riscv_agent_config::type_id::create(
            "cfg"
        );

        cfg.vif = vif;
        cfg.is_active = UVM_ACTIVE;
        cfg.enable_retire_monitor = 1;
        cfg.enable_power_monitor = 1;

        uvm_config_db#(riscv_agent_config)::set(
            this, "agent", "cfg", cfg
        );

        uvm_config_db#(string)::set(
            this,
            "scoreboard",
            "program_file",
            "../programs/hex/rv32i_full_test.hex"
        );

        agent = riscv_agent::type_id::create(
            "agent", this
        );

        scoreboard = riscv_scoreboard::type_id::create(
            "scoreboard", this
        );

    endfunction

    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        agent.retire_ap.connect(
            scoreboard.retire_imp
        );

    endfunction

    function void check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)
            passed++;
        else begin

            failed++;

            `uvm_error("STAGE4_CHECK", message)

        end

    endfunction

    virtual task run_phase(
        uvm_phase phase
    );

        riscv_reset_sequence reset_seq;
        riscv_run_sequence run_seq;
        riscv_halt_sequence halt_seq;

        int unsigned run_cycles;

        string csv_filename;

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

        // Reset processor.

        reset_seq.reset_cycles = 5;

        reset_seq.start(agent.sequencer);

        // Execute one cycle at a time until
        // the reference scoreboard completes.

        run_seq.run_cycles = 1;

        run_cycles = 0;

        while (!scoreboard.completed &&
               run_cycles < 1000) begin

            run_seq.start(agent.sequencer);

            #1ps;

            run_cycles++;

        end

        // Halt immediately after completion.

        halt_seq.halt_cycles = 5;

        halt_seq.start(agent.sequencer);

        #1ps;

        // Final verification checks.

        check_result(
            scoreboard.completed,
            "Program completion"
        );

        check_result(
            scoreboard.packet_count == 253,
            "Retirement packet count"
        );

        check_result(
            scoreboard.matched_packets == 253,
            "Matched retirement packets"
        );

        check_result(
            scoreboard.mismatched_packets == 0,
            "Zero packet mismatches"
        );

        check_result(
            scoreboard.field_checks == 3795,
            "Architectural field count"
        );

        check_result(
            scoreboard.field_failed == 0,
            "Zero architectural field failures"
        );

        check_result(
            scoreboard.final_state_ok(),
            "Reference model final state"
        );

        check_result(
            vif.instruction_count == 64'd253,
            "Hardware retirement count"
        );

        check_result(
            agent.retire_monitor.packet_count ==
            scoreboard.packet_count,
            "Monitor and scoreboard accounting"
        );

        check_result(
            vif.fault_halted === 1'b0,
            "No processor fault"
        );

        check_result(
            vif.halted === 1'b1,
            "Processor halted after completion"
        );

        check_result(
            run_cycles < 1000,
            "Program completed before timeout"
        );

        // Save separate results for each mode.

        csv_filename = $sformatf(
            "../reports/uvm/results/uvm_stage4_D%0d.csv",
            vif.active_power_mode
        );

        csv_fd = $fopen(csv_filename, "w");

        if (csv_fd == 0)
            `uvm_fatal("CSV", "Cannot open results file")

        $fdisplay(csv_fd, "Metric,Value");

        $fdisplay(csv_fd, "Power_Mode,%0d",
            vif.active_power_mode);

        $fdisplay(csv_fd, "Retirement_Packets,%0d",
            scoreboard.packet_count);

        $fdisplay(csv_fd, "Matched_Packets,%0d",
            scoreboard.matched_packets);

        $fdisplay(csv_fd, "Mismatched_Packets,%0d",
            scoreboard.mismatched_packets);

        $fdisplay(csv_fd, "Field_Checks,%0d",
            scoreboard.field_checks);

        $fdisplay(csv_fd, "Field_Passed,%0d",
            scoreboard.field_passed);

        $fdisplay(csv_fd, "Field_Failed,%0d",
            scoreboard.field_failed);

        $fdisplay(csv_fd, "Control_Checks,%0d",
            passed + failed);

        $fdisplay(csv_fd, "Total_Checks,%0d",
            scoreboard.field_checks + passed + failed);

        $fdisplay(csv_fd, "Passed,%0d",
            scoreboard.field_passed + passed);

        $fdisplay(csv_fd, "Failed,%0d",
            scoreboard.field_failed + failed);

        $fclose(csv_fd);

        $display("====================================");
        $display(" UVM STAGE 4 SCOREBOARD SUMMARY");
        $display("====================================");

        $display("Power mode         : D%0d",
            vif.active_power_mode);

        $display("Retirement packets : %0d",
            scoreboard.packet_count);

        $display("Matched packets    : %0d",
            scoreboard.matched_packets);

        $display("Mismatched packets : %0d",
            scoreboard.mismatched_packets);

        $display("Field checks       : %0d",
            scoreboard.field_checks);

        $display("Control checks     : %0d",
            passed + failed);

        $display("Total checks       : %0d",
            scoreboard.field_checks + passed + failed);

        $display("Passed             : %0d",
            scoreboard.field_passed + passed);

        $display("Failed             : %0d",
            scoreboard.field_failed + failed);

        if (failed == 0 &&
            scoreboard.field_failed == 0)
            $display("UVM STAGE 4 VERIFICATION PASSED");
        else
            `uvm_fatal(
                "STAGE4",
                "Architectural verification failed"
            )

        phase.drop_objection(this);

    endtask

endclass

`endif
