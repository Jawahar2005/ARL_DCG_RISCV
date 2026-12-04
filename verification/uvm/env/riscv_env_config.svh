`ifndef RISCV_ENV_CONFIG_SVH
`define RISCV_ENV_CONFIG_SVH

class riscv_env_config extends uvm_object;

    `uvm_object_utils(riscv_env_config)

    virtual riscv_uvm_if vif;

    uvm_active_passive_enum is_active = UVM_ACTIVE;

    bit enable_scoreboard = 1;
    bit enable_coverage = 1;

    bit enable_retire_monitor = 1;
    bit enable_power_monitor = 1;

    string program_file =
        "../programs/hex/rv32i_full_test.hex";

    function new(
        string name = "riscv_env_config"
    );

        super.new(name);

    endfunction

    function bit is_valid();

        if (vif == null)
            return 0;

        if (enable_scoreboard &&
            !enable_retire_monitor)
            return 0;

        if (enable_scoreboard &&
            program_file == "")
            return 0;

        if (enable_coverage &&
            !enable_retire_monitor &&
            !enable_power_monitor)
            return 0;

        return 1;

    endfunction

    virtual function string convert2string();

        return $sformatf(
            "Active=%0d Scoreboard=%0b Coverage=%0b Retire_monitor=%0b Power_monitor=%0b Program=%s",
            is_active,
            enable_scoreboard,
            enable_coverage,
            enable_retire_monitor,
            enable_power_monitor,
            program_file
        );

    endfunction

endclass

`endif
