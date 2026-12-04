`ifndef RISCV_UVM_STAGE3_TEST_SVH
`define RISCV_UVM_STAGE3_TEST_SVH

class riscv_uvm_stage3_test extends uvm_test;

    `uvm_component_utils(riscv_uvm_stage3_test)

    virtual riscv_uvm_if vif;

    riscv_agent_config cfg;
    riscv_agent agent;
    riscv_stage3_subscriber subscriber;

    int csv_fd;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual riscv_uvm_if)::get(
            this, "", "vif", vif
        ))
            `uvm_fatal("STAGE3_CFG", "Virtual interface missing")

        cfg = riscv_agent_config::type_id::create("cfg");

        cfg.vif = vif;
        cfg.is_active = UVM_ACTIVE;
        cfg.enable_retire_monitor = 1;
        cfg.enable_power_monitor = 1;

        uvm_config_db#(riscv_agent_config)::set(
            this, "agent", "cfg", cfg
        );

        agent = riscv_agent::type_id::create(
            "agent", this
        );

        subscriber = riscv_stage3_subscriber::type_id::create(
            "subscriber", this
        );

    endfunction

    virtual function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        agent.retire_ap.connect(subscriber.retire_imp);
        agent.power_ap.connect(subscriber.power_imp);

    endfunction

    virtual task run_phase(uvm_phase phase);

        riscv_reset_sequence reset_seq;
        riscv_run_sequence run_seq;
        riscv_halt_sequence halt_seq;
        riscv_bypass_sequence bypass_seq;

        int unsigned retired_before_halt;
        int unsigned resume_cycles;

        logic [63:0] bank_before;
        logic [63:0] bit_before;

        phase.raise_objection(this);

        reset_seq =
            riscv_reset_sequence::type_id::create("reset_seq");

        run_seq =
            riscv_run_sequence::type_id::create("run_seq");

        halt_seq =
            riscv_halt_sequence::type_id::create("halt_seq");

        bypass_seq =
            riscv_bypass_sequence::type_id::create("bypass_seq");

        // Phase 1: Reset processor.

        reset_seq.reset_cycles = 5;
        reset_seq.start(agent.sequencer);

        // Phase 2: Normal execution.

        run_seq.run_cycles = 100;
        run_seq.start(agent.sequencer);

        #1ps;

        retired_before_halt = subscriber.retire_packets;

        subscriber.check_result(
            retired_before_halt > 0,
            "Processor executed instructions"
        );

        // Phase 3: Halt processor.

        halt_seq.halt_cycles = 10;
        halt_seq.start(agent.sequencer);

        #1ps;

        subscriber.check_result(
            subscriber.retire_packets == retired_before_halt,
            "No retirement during halt"
        );

        subscriber.check_result(
            vif.halted === 1'b1,
            "Processor halted"
        );

        bank_before = vif.actual_bank_edges;
        bit_before = vif.actual_bit_edges;

        // Phase 4: Clock bypass while halted.

        bypass_seq.bypass_cycles = 8;
        bypass_seq.start(agent.sequencer);

        #1ps;

        subscriber.check_result(
            subscriber.retire_packets == retired_before_halt,
            "No retirement during test bypass"
        );

        subscriber.check_result(
            vif.actual_bank_edges - bank_before == 64'd32,
            "Eight bypass cycles across four banks"
        );

        subscriber.check_result(
            vif.actual_bit_edges - bit_before == 64'd808,
            "Eight bypass cycles across 101 bits"
        );

        // Phase 5: Resume until program completion.

        run_seq.run_cycles = 1;
        resume_cycles = 0;

        while (!subscriber.completed &&
               resume_cycles < 1000) begin

            run_seq.start(agent.sequencer);

            #1ps;

            resume_cycles++;

        end

        subscriber.check_result(
            subscriber.completed,
            "Program success marker observed"
        );

        subscriber.check_result(
            subscriber.retire_packets == 253,
            "Exactly 253 instructions retired"
        );

        // Phase 6: Final halt.

        halt_seq.halt_cycles = 5;
        halt_seq.start(agent.sequencer);

        #1ps;

        subscriber.check_result(
            subscriber.retire_packets == 253,
            "Retirement count retained during final halt"
        );

        subscriber.check_result(
            agent.retire_monitor.packet_count ==
            subscriber.retire_packets,
            "Retirement analysis port accounting"
        );

        subscriber.check_result(
            agent.power_monitor.packet_count ==
            subscriber.power_packets,
            "Power analysis port accounting"
        );

        subscriber.check_result(
            vif.instruction_count == 64'd253,
            "Hardware retirement counter"
        );

        subscriber.check_result(
            vif.fault_halted === 1'b0,
            "No processor fault"
        );

        subscriber.check_result(
            vif.halted === 1'b1,
            "Final processor halt"
        );

        subscriber.check_result(
            subscriber.last_power != null,
            "Power transaction received"
        );

        // Save verification results.

        csv_fd = $fopen(
            "../reports/uvm/results/uvm_stage3_results.csv",
            "w"
        );

        if (csv_fd == 0)
            `uvm_fatal("CSV", "Cannot open Stage 3 CSV")

        $fdisplay(csv_fd, "Metric,Value");

        $fdisplay(csv_fd, "Retirement_Packets,%0d",
            subscriber.retire_packets);

        $fdisplay(csv_fd, "Power_Packets,%0d",
            subscriber.power_packets);

        $fdisplay(csv_fd, "Resume_Cycles,%0d",
            resume_cycles);

        $fdisplay(csv_fd, "Total_Checks,%0d",
            subscriber.passed + subscriber.failed);

        $fdisplay(csv_fd, "Passed,%0d",
            subscriber.passed);

        $fdisplay(csv_fd, "Failed,%0d",
            subscriber.failed);

        $fclose(csv_fd);

        // Display verification summary.

        $display("====================================");
        $display(" UVM STAGE 3 VERIFICATION SUMMARY");
        $display("====================================");

        $display("Retirement packets : %0d",
            subscriber.retire_packets);

        $display("Power packets      : %0d",
            subscriber.power_packets);

        $display("Resume cycles      : %0d",
            resume_cycles);

        $display("Hardware retired   : %0d",
            vif.instruction_count);

        if (subscriber.last_power != null)
            $display("POWER TRANSACTION: %s",
                subscriber.last_power.convert2string());

        $display("Total checks       : %0d",
            subscriber.passed + subscriber.failed);

        $display("Passed             : %0d",
            subscriber.passed);

        $display("Failed             : %0d",
            subscriber.failed);

        if (subscriber.failed == 0)
            $display("UVM STAGE 3 VERIFICATION PASSED");
        else
            `uvm_fatal("STAGE3", "Verification failed")

        phase.drop_objection(this);

    endtask

endclass

`endif
