`ifndef RISCV_AGENT_CONFIG_SVH
`define RISCV_AGENT_CONFIG_SVH

class riscv_agent_config extends uvm_object;

    `uvm_object_utils(riscv_agent_config)

    virtual riscv_uvm_if vif;

    uvm_active_passive_enum is_active = UVM_ACTIVE;

    bit enable_retire_monitor = 1;
    bit enable_power_monitor = 1;

    function new(string name = "riscv_agent_config");
        super.new(name);
    endfunction

endclass

`endif
