`ifndef RISCV_MEMORY_COVERAGE_SUBSCRIBER_SVH
`define RISCV_MEMORY_COVERAGE_SUBSCRIBER_SVH

class riscv_memory_coverage_subscriber
    extends uvm_subscriber #(riscv_retire_item);

    `uvm_component_utils(
        riscv_memory_coverage_subscriber
    )

    riscv_memory_cross_coverage memory_cov;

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

        memory_cov =
            riscv_memory_cross_coverage::
            type_id::create("memory_cov");


        if (memory_cov == null)

            `uvm_fatal(
                "MEM_COV_BUILD",
                "Memory coverage creation failed"
            )

    endfunction


    virtual function void write(
        riscv_retire_item t
    );

        received_packets++;

        memory_cov.sample_packet(t);

    endfunction


    virtual function void report_phase(
        uvm_phase phase
    );

        super.report_phase(phase);


        `uvm_info(
            "MEM_COV_REPORT",
            $sformatf(
                "Received retirement packets=%0d",
                received_packets
            ),
            UVM_NONE
        )


        memory_cov.print_summary();

    endfunction

endclass

`endif
