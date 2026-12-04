`ifndef RISCV_RANDOM_CONTROL_SEQUENCE_SVH
`define RISCV_RANDOM_CONTROL_SEQUENCE_SVH

class riscv_random_control_sequence extends uvm_sequence #(riscv_control_item);

    `uvm_object_utils(riscv_random_control_sequence)

    int unsigned num_transactions = 100;

    int unsigned operation_hits[0:3];

    int unsigned expected_cycles = 0;

    bit [2:0] expected_signals[$];

    function new(
        string name = "riscv_random_control_sequence"
    );
        super.new(name);
    endfunction

    virtual task body();

        riscv_control_item item;

        bit [2:0] expected_value;

        expected_cycles = 0;
        expected_signals.delete();

        foreach (operation_hits[i])
            operation_hits[i] = 0;

        repeat (num_transactions) begin

            item = riscv_control_item::type_id::create(
                "random_item"
            );

            start_item(item);

            if (!item.randomize())
                `uvm_fatal("RAND_SEQ", "Randomization failed")

            operation_hits[int'(item.operation)]++;

            expected_cycles += item.duration_cycles;

            case (item.operation)

                CTRL_RESET:
                    expected_value = 3'b000;

                CTRL_RUN:
                    expected_value = 3'b100;

                CTRL_HALT:
                    expected_value = 3'b110;

                CTRL_TEST_BYPASS:
                    expected_value = 3'b111;

                default:
                    `uvm_fatal("RAND_SEQ", "Invalid operation")

            endcase

            repeat (item.duration_cycles)
                expected_signals.push_back(expected_value);

            finish_item(item);

        end

    endtask

endclass

`endif
