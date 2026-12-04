`ifndef RISCV_UVM_ENV_SVH
`define RISCV_UVM_ENV_SVH

class riscv_uvm_env extends uvm_env;

    `uvm_component_utils(riscv_uvm_env)

    riscv_env_config cfg;

    riscv_agent_config agent_cfg;

    riscv_agent agent;

    riscv_scoreboard scoreboard;

    riscv_coverage_collector coverage_collector;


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

        if (!uvm_config_db#(
            riscv_env_config
        )::get(this, "", "cfg", cfg))

            `uvm_fatal(
                "ENV_CFG",
                "Environment configuration missing"
            )

        if (cfg == null)

            `uvm_fatal(
                "ENV_CFG",
                "Null environment configuration"
            )

        if (!cfg.is_valid())

            `uvm_fatal(
                "ENV_CFG",
                "Invalid environment configuration"
            )


        agent_cfg =
            riscv_agent_config::type_id::create(
                "agent_cfg"
            );

        agent_cfg.vif = cfg.vif;

        agent_cfg.is_active =
            cfg.is_active;

        agent_cfg.enable_retire_monitor =
            cfg.enable_retire_monitor;

        agent_cfg.enable_power_monitor =
            cfg.enable_power_monitor;


        uvm_config_db#(
            riscv_agent_config
        )::set(
            this,
            "agent",
            "cfg",
            agent_cfg
        );


        agent =
            riscv_agent::type_id::create(
                "agent",
                this
            );


        if (cfg.enable_scoreboard) begin

            uvm_config_db#(string)::set(
                this,
                "scoreboard",
                "program_file",
                cfg.program_file
            );

            scoreboard =
                riscv_scoreboard::type_id::create(
                    "scoreboard",
                    this
                );

        end


        if (cfg.enable_coverage)

            coverage_collector =
                riscv_coverage_collector::
                type_id::create(
                    "coverage_collector",
                    this
                );


        `uvm_info(
            "ENV_BUILD",
            cfg.convert2string(),
            UVM_MEDIUM
        )

    endfunction


    virtual function void connect_phase(
        uvm_phase phase
    );

        super.connect_phase(phase);

        if (cfg.enable_scoreboard)

            agent.retire_ap.connect(
                scoreboard.retire_imp
            );


        if (cfg.enable_coverage) begin

            if (cfg.enable_retire_monitor)

                agent.retire_ap.connect(
                    coverage_collector.retire_imp
                );

            if (cfg.enable_power_monitor)

                agent.power_ap.connect(
                    coverage_collector.power_imp
                );

        end


        `uvm_info(
            "ENV_CONNECT",
            "Environment connections completed",
            UVM_MEDIUM
        )

    endfunction

endclass

`endif
