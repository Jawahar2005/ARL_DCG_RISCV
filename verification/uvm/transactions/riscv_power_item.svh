`ifndef RISCV_POWER_ITEM_SVH
`define RISCV_POWER_ITEM_SVH

class riscv_power_item extends uvm_sequence_item;

    logic [2:0] power_mode;

    logic rst_n;
    logic halt_req;
    logic test_en;

    logic halted;
    logic fault_halted;

    logic [31:0] current_pc;

    logic [63:0] cycle_count;
    logic [63:0] instruction_count;
    logic [63:0] stall_count;
    logic [63:0] redirect_count;

    logic [63:0] possible_bank_edges;
    logic [63:0] actual_bank_edges;
    logic [63:0] suppressed_bank_edges;

    logic [63:0] possible_bit_edges;
    logic [63:0] actual_bit_edges;
    logic [63:0] suppressed_bit_edges;

    int unsigned reset_epoch;
    time sample_time;

    // Factory registration without field macros.

    `uvm_object_utils(riscv_power_item)

    function new(string name = "riscv_power_item");
        super.new(name);
    endfunction

    // Explicit transaction copying.

    virtual function void do_copy(uvm_object rhs);

        riscv_power_item other;

        if (!$cast(other, rhs)) begin
            `uvm_fatal("POWER_COPY", "Invalid transaction type")
            return;
        end

        super.do_copy(rhs);

        power_mode = other.power_mode;

        rst_n = other.rst_n;
        halt_req = other.halt_req;
        test_en = other.test_en;

        halted = other.halted;
        fault_halted = other.fault_halted;

        current_pc = other.current_pc;

        cycle_count = other.cycle_count;
        instruction_count = other.instruction_count;
        stall_count = other.stall_count;
        redirect_count = other.redirect_count;

        possible_bank_edges = other.possible_bank_edges;
        actual_bank_edges = other.actual_bank_edges;
        suppressed_bank_edges = other.suppressed_bank_edges;

        possible_bit_edges = other.possible_bit_edges;
        actual_bit_edges = other.actual_bit_edges;
        suppressed_bit_edges = other.suppressed_bit_edges;

        reset_epoch = other.reset_epoch;
        sample_time = other.sample_time;

    endfunction

    // Performance metrics.

    function real get_cpi();

        if (instruction_count == 0)
            return 0.0;

        return real'(cycle_count) /
               real'(instruction_count);

    endfunction

    function real get_ipc();

        if (cycle_count == 0)
            return 0.0;

        return real'(instruction_count) /
               real'(cycle_count);

    endfunction

    // Clock suppression metrics.

    function real get_bank_suppression();

        if (possible_bank_edges == 0)
            return 0.0;

        return 100.0 *
               real'(suppressed_bank_edges) /
               real'(possible_bank_edges);

    endfunction

    function real get_bit_suppression();

        if (possible_bit_edges == 0)
            return 0.0;

        return 100.0 *
               real'(suppressed_bit_edges) /
               real'(possible_bit_edges);

    endfunction

    // Counter validation.

    function bit counters_valid();

        if ($isunknown(cycle_count))
            return 0;

        if ($isunknown(instruction_count))
            return 0;

        if ($isunknown(stall_count))
            return 0;

        if ($isunknown(redirect_count))
            return 0;

        if ($isunknown(possible_bank_edges))
            return 0;

        if ($isunknown(actual_bank_edges))
            return 0;

        if ($isunknown(suppressed_bank_edges))
            return 0;

        if ($isunknown(possible_bit_edges))
            return 0;

        if ($isunknown(actual_bit_edges))
            return 0;

        if ($isunknown(suppressed_bit_edges))
            return 0;

        if (actual_bank_edges > possible_bank_edges)
            return 0;

        if (actual_bit_edges > possible_bit_edges)
            return 0;

        if (suppressed_bank_edges !=
            possible_bank_edges - actual_bank_edges)
            return 0;

        if (suppressed_bit_edges !=
            possible_bit_edges - actual_bit_edges)
            return 0;

        return 1;

    endfunction

    // Transaction reporting.

    virtual function string convert2string();

        return $sformatf(
            "D%0d cycles=%0d retired=%0d CPI=%0.6f IPC=%0.6f bank_suppression=%0.4f%% bit_suppression=%0.4f%%",
            power_mode,
            cycle_count,
            instruction_count,
            get_cpi(),
            get_ipc(),
            get_bank_suppression(),
            get_bit_suppression()
        );

    endfunction

endclass

`endif
