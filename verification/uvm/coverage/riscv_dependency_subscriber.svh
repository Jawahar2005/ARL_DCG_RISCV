`ifndef RISCV_DEPENDENCY_SUBSCRIBER_SVH
`define RISCV_DEPENDENCY_SUBSCRIBER_SVH

class riscv_dependency_subscriber
    extends uvm_subscriber #(riscv_retire_item);

    `uvm_component_utils(
        riscv_dependency_subscriber
    )

    riscv_dependency_coverage dependency_cov;

    int unsigned received_packets = 0;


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

        dependency_cov =
            riscv_dependency_coverage::
            type_id::create("dependency_cov");

    endfunction


    virtual function void write(
        riscv_retire_item t
    );

        received_packets++;

        dependency_cov.sample_packet(t);

    endfunction


    virtual function void report_phase(
        uvm_phase phase
    );

        super.report_phase(phase);

        dependency_cov.print_summary();

    endfunction

endclass

`endif
