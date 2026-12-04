`ifndef RISCV_CONTROL_ITEM_SVH
`define RISCV_CONTROL_ITEM_SVH


typedef enum bit [2:0] {

CTRL_RESET,
CTRL_RUN,
CTRL_HALT,
CTRL_TEST_BYPASS

} riscv_control_op_e;

class riscv_control_item extends uvm_sequence_item;

// Randomizable stimulus.

rand riscv_control_op_e operation;

rand int unsigned duration_cycles;

// ==========================================
// CONSTRAINTS
// ==========================================

constraint valid_duration_c {

duration_cycles inside {[1:100]};

if (operation == CTRL_RESET)

duration_cycles inside {[3:10]};

if (operation == CTRL_HALT)

duration_cycles inside {[1:50]};

if (operation == CTRL_TEST_BYPASS)

duration_cycles inside {[1:20]};

}

// ==========================================
// UVM FACTORY REGISTRATION
// ==========================================

`uvm_object_utils_begin(riscv_control_item)

`uvm_field_enum(riscv_control_op_e, operation, UVM_ALL_ON)

`uvm_field_int(duration_cycles, UVM_ALL_ON)

`uvm_object_utils_end

// ==========================================
// CONSTRUCTOR
// ==========================================

function new(
string name = "riscv_control_item"
);

super.new(name);

endfunction

// ==========================================
// STRING REPRESENTATION
// ==========================================

virtual function string convert2string();

return $sformatf(
"operation=%s duration=%0d",
operation.name(),
duration_cycles
);

endfunction

endclass

`endif
