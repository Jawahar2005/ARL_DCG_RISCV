`ifndef RISCV_HALT_SEQUENCE_SVH
`define RISCV_HALT_SEQUENCE_SVH

class riscv_halt_sequence extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_halt_sequence)

    int unsigned halt_cycles = 10;

    function new(string name = "riscv_halt_sequence");
        super.new(name);
    endfunction

    virtual task body();

        riscv_control_item item;

        item = riscv_control_item::type_id::create("halt_item");

        start_item(item);

        item.operation = CTRL_HALT;
        item.duration_cycles = halt_cycles;

        finish_item(item);

    endtask

endclass

`endif
