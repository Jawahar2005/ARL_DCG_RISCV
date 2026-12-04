`ifndef RISCV_RESET_SEQUENCE_SVH
`define RISCV_RESET_SEQUENCE_SVH

class riscv_reset_sequence extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_reset_sequence)

    int unsigned reset_cycles = 5;

    function new(string name = "riscv_reset_sequence");
        super.new(name);
    endfunction

    virtual task body();

        riscv_control_item item;

        item = riscv_control_item::type_id::create("reset_item");

        start_item(item);

        item.operation = CTRL_RESET;
        item.duration_cycles = reset_cycles;

        finish_item(item);

    endtask

endclass

`endif
