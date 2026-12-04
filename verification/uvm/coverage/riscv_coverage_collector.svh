`ifndef RISCV_COVERAGE_COLLECTOR_SVH
`define RISCV_COVERAGE_COLLECTOR_SVH

`uvm_analysis_imp_decl(_cov_retire)
`uvm_analysis_imp_decl(_cov_power)

class riscv_coverage_collector extends uvm_component;

    `uvm_component_utils(riscv_coverage_collector)

    uvm_analysis_imp_cov_retire #(
        riscv_retire_item,
        riscv_coverage_collector
    ) retire_imp;

    uvm_analysis_imp_cov_power #(
        riscv_power_item,
        riscv_coverage_collector
    ) power_imp;

    riscv_instruction_coverage instruction_cov;

    riscv_power_coverage power_cov;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

        retire_imp = new("retire_imp", this);

        power_imp = new("power_imp", this);

    endfunction


    virtual function void build_phase(
        uvm_phase phase
    );

        super.build_phase(phase);

        instruction_cov =
            riscv_instruction_coverage::type_id::create(
                "instruction_cov"
            );

        power_cov =
            riscv_power_coverage::type_id::create(
                "power_cov"
            );

    endfunction


    virtual function void write_cov_retire(
        riscv_retire_item item
    );

        instruction_cov.sample_packet(item);

    endfunction


    virtual function void write_cov_power(
        riscv_power_item item
    );

        power_cov.sample_packet(item);

    endfunction


    virtual function void report_phase(
        uvm_phase phase
    );

        super.report_phase(phase);

        instruction_cov.print_summary();

        power_cov.print_summary();

    endfunction

endclass

`endif
