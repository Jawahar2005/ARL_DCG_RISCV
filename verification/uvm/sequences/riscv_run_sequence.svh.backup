`ifndef RISCV_RUN_SEQUENCE_SVH
`define RISCV_RUN_SEQUENCE_SVH

class riscv_run_sequence extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_run_sequence)

    int unsigned run_cycles = 100;

    function new(string name = "riscv_run_sequence");
        super.new(name);
    endfunction

    virtual task body();

        riscv_control_item item;

        item = riscv_control_item::type_id::create("run_item");

        start_item(item);

        item.operation = CTRL_RUN;
        item.duration_cycles = run_cycles;

        finish_item(item);

    endtask

endclass

`endif
