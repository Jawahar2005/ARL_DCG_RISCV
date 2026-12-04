`ifndef RISCV_AGENT_SVH
`define RISCV_AGENT_SVH

class riscv_agent extends uvm_agent;

    `uvm_component_utils(riscv_agent)

    riscv_agent_config cfg;

    riscv_sequencer sequencer;
    riscv_driver driver;

    riscv_retire_monitor retire_monitor;
    riscv_power_monitor power_monitor;

    uvm_analysis_port #(riscv_retire_item) retire_ap;
    uvm_analysis_port #(riscv_power_item) power_ap;

    function new(string name, uvm_component parent);

        super.new(name, parent);

        retire_ap = new("retire_ap", this);
        power_ap = new("power_ap", this);

    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(riscv_agent_config)::get(
            this, "", "cfg", cfg
        ))
            `uvm_fatal("AGENT_CFG", "Agent configuration missing")

        if (cfg == null)
            `uvm_fatal("AGENT_CFG", "Null configuration")

        if (cfg.vif == null)
            `uvm_fatal("AGENT_CFG", "Null virtual interface")

        is_active = cfg.is_active;

        uvm_config_db#(virtual riscv_uvm_if)::set(
            this, "*", "vif", cfg.vif
        );

        if (cfg.is_active == UVM_ACTIVE) begin

            sequencer = riscv_sequencer::type_id::create(
                "sequencer", this
            );

            driver = riscv_driver::type_id::create(
                "driver", this
            );

        end

        if (cfg.enable_retire_monitor)

            retire_monitor =
                riscv_retire_monitor::type_id::create(
                    "retire_monitor", this
                );

        if (cfg.enable_power_monitor)

            power_monitor =
                riscv_power_monitor::type_id::create(
                    "power_monitor", this
                );

    endfunction

    virtual function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        if (cfg.is_active == UVM_ACTIVE)

            driver.seq_item_port.connect(
                sequencer.seq_item_export
            );

        if (retire_monitor != null)

            retire_monitor.ap.connect(retire_ap);

        if (power_monitor != null)

            power_monitor.ap.connect(power_ap);

    endfunction

endclass

`endif
