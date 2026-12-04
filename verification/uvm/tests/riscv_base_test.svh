`ifndef RISCV_BASE_TEST_SVH
`define RISCV_BASE_TEST_SVH

class riscv_base_test extends uvm_test;

    `uvm_component_utils(riscv_base_test)

    virtual riscv_uvm_if vif;

    riscv_env_config cfg;

    riscv_uvm_env env;

    int unsigned passed = 0;
    int unsigned failed = 0;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    virtual function void configure_env();

        cfg.is_active = UVM_ACTIVE;

        cfg.enable_scoreboard = 1;

        cfg.enable_coverage = 1;

        cfg.enable_retire_monitor = 1;

        cfg.enable_power_monitor = 1;

        cfg.program_file =
            "../programs/hex/rv32i_full_test.hex";

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        if (!uvm_config_db#(
            virtual riscv_uvm_if
        )::get(this, "", "vif", vif))

            `uvm_fatal(
                "BASE_TEST",
                "Virtual interface not found"
            )


        cfg =
            riscv_env_config::type_id::create(
                "cfg"
            );

        cfg.vif = vif;

        configure_env();


        uvm_config_db#(
            riscv_env_config
        )::set(
            this,
            "env",
            "cfg",
            cfg
        );


        env =
            riscv_uvm_env::type_id::create(
                "env",
                this
            );

    endfunction


    virtual function void end_of_elaboration_phase(
        uvm_phase phase
    );

        super.end_of_elaboration_phase(phase);

        uvm_top.print_topology();

    endfunction


    function void check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            `uvm_error("BASE_CHECK", message)

        end

    endfunction


    task reset_processor(
        int unsigned cycles = 5
    );

        riscv_reset_sequence seq;

        seq =
            riscv_reset_sequence::type_id::create(
                "reset_seq"
            );

        seq.reset_cycles = cycles;

        seq.start(env.agent.sequencer);

        #1ps;

    endtask


    task run_processor(
        int unsigned cycles = 1
    );

        riscv_run_sequence seq;

        seq =
            riscv_run_sequence::type_id::create(
                "run_seq"
            );

        seq.run_cycles = cycles;

        seq.start(env.agent.sequencer);

        #1ps;

    endtask


    task halt_processor(
        int unsigned cycles = 5
    );

        riscv_halt_sequence seq;

        seq =
            riscv_halt_sequence::type_id::create(
                "halt_seq"
            );

        seq.halt_cycles = cycles;

        seq.start(env.agent.sequencer);

        #1ps;

    endtask


    task bypass_processor(
        int unsigned cycles = 8
    );

        riscv_bypass_sequence seq;

        seq =
            riscv_bypass_sequence::type_id::create(
                "bypass_seq"
            );

        seq.bypass_cycles = cycles;

        seq.start(env.agent.sequencer);

        #1ps;

    endtask

endclass

`endif
