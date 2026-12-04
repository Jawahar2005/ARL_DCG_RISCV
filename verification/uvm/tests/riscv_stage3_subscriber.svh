`ifndef RISCV_STAGE3_SUBSCRIBER_SVH
`define RISCV_STAGE3_SUBSCRIBER_SVH

`uvm_analysis_imp_decl(_retire)
`uvm_analysis_imp_decl(_power)

class riscv_stage3_subscriber extends uvm_component;

    `uvm_component_utils(riscv_stage3_subscriber)

    uvm_analysis_imp_retire #(
        riscv_retire_item,
        riscv_stage3_subscriber
    ) retire_imp;

    uvm_analysis_imp_power #(
        riscv_power_item,
        riscv_stage3_subscriber
    ) power_imp;

    int unsigned passed = 0;
    int unsigned failed = 0;

    int unsigned retire_packets = 0;
    int unsigned power_packets = 0;

    logic [63:0] expected_order = 0;

    bit completed = 0;

    riscv_power_item last_power;

    function new(string name, uvm_component parent);

        super.new(name, parent);

        retire_imp = new("retire_imp", this);
        power_imp = new("power_imp", this);

    endfunction

    function void check_result(
        logic condition,
        string message
    );

        if (condition === 1'b1)
            passed++;

        else begin

            failed++;

            `uvm_error("STAGE3_CHECK", message)

        end

    endfunction

    function void write_retire(riscv_retire_item item);

        retire_packets++;

        check_result(
            item.valid === 1'b1,
            "Valid retirement"
        );

        check_result(
            !item.has_unknown(),
            "Known retirement fields"
        );

        check_result(
            item.order === expected_order,
            $sformatf(
                "Retirement order expected=%0d actual=%0d",
                expected_order,
                item.order
            )
        );

        check_result(
            item.pc[1:0] === 2'b00,
            "Aligned retirement PC"
        );

        check_result(
            item.next_pc[1:0] === 2'b00,
            "Aligned next PC"
        );

        check_result(
            item.power_mode === 3'd4,
            "D4 retirement mode"
        );

        check_result(
            item.reset_epoch == 1,
            "Retirement reset epoch"
        );

        check_result(
            !(item.mem_read && item.mem_write),
            "No simultaneous load and store"
        );

        check_result(
            !(item.reg_write && item.rd == 0),
            "No architectural x0 write"
        );

        expected_order++;

        if (item.pc == 32'h00000400 &&
            item.reg_write &&
            item.rd == 5'd31 &&
            item.rd_data == 32'd1) begin

            completed = 1;

            `uvm_info("PROGRAM_COMPLETE",
                $sformatf(
                    "PC=%08h Retired=%0d x31=%0d",
                    item.pc,
                    retire_packets,
                    item.rd_data
                ),
                UVM_LOW
            )

        end

    endfunction

    function void write_power(riscv_power_item item);

        power_packets++;

        check_result(
            item.counters_valid(),
            "Valid clock-event counters"
        );

        check_result(
            item.power_mode === 3'd4,
            "D4 power mode"
        );

        check_result(
            item.reset_epoch == 1,
            "Power reset epoch"
        );

        check_result(
            item.fault_halted === 1'b0,
            "No unexpected processor fault"
        );

        check_result(
            item.rst_n === 1'b1,
            "Power sample outside reset"
        );

        check_result(
            item.instruction_count <= item.cycle_count,
            "Retirement count within cycle count"
        );

        check_result(
            !$isunknown({
                item.current_pc,
                item.halted,
                item.halt_req,
                item.test_en
            }),
            "Known processor status"
        );

        if (last_power != null) begin

            check_result(
                item.cycle_count >= last_power.cycle_count,
                "Monotonic cycle counter"
            );

            check_result(
                item.instruction_count >=
                last_power.instruction_count,
                "Monotonic instruction counter"
            );

            check_result(
                item.actual_bank_edges >=
                last_power.actual_bank_edges,
                "Monotonic bank counter"
            );

            check_result(
                item.actual_bit_edges >=
                last_power.actual_bit_edges,
                "Monotonic bit counter"
            );

        end

        last_power = item;

    endfunction

endclass

`endif
