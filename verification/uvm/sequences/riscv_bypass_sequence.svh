`ifndef RISCV_BYPASS_SEQUENCE_SVH
`define RISCV_BYPASS_SEQUENCE_SVH

class riscv_bypass_sequence extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_bypass_sequence)

    int unsigned bypass_cycles = 8;

    function new(string name = "riscv_bypass_sequence");
        super.new(name);
    endfunction

    virtual task body();

        riscv_control_item item;

        item = riscv_control_item::type_id::create("bypass_item");

        start_item(item);

        item.operation = CTRL_TEST_BYPASS;
        item.duration_cycles = bypass_cycles;

        finish_item(item);

    endtask

endclass

`endif
