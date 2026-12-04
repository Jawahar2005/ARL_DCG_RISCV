`ifndef RISCV_POWER_PROTOCOL_SUBSCRIBER_SVH
`define RISCV_POWER_PROTOCOL_SUBSCRIBER_SVH

class riscv_power_protocol_subscriber
    extends uvm_subscriber #(riscv_power_item);

    `uvm_component_utils(
        riscv_power_protocol_subscriber
    )

    riscv_power_item previous;

    int unsigned total_samples = 0;

    int unsigned stable_halt_samples = 0;

    int unsigned stable_bypass_samples = 0;

    int unsigned run_samples = 0;

    int unsigned skipped_samples = 0;

    int unsigned passed = 0;

    int unsigned failed = 0;

    longint unsigned halt_possible_edges = 0;

    longint unsigned halt_actual_edges = 0;

    longint unsigned halt_suppressed_edges = 0;

    longint unsigned bypass_possible_edges = 0;

    longint unsigned bypass_actual_edges = 0;


    function new(
        string name,
        uvm_component parent
    );

        super.new(name, parent);

    endfunction


    // =====================================
    // Verification helper
    // =====================================

    function void check_protocol(
        logic condition,
        string message
    );

        if (condition === 1'b1)

            passed++;

        else begin

            failed++;

            `uvm_error(
                "POWER_PROTOCOL",
                message
            )

        end

    endfunction


    // =====================================
    // Power monitor subscriber
    // =====================================

    virtual function void write(
        riscv_power_item t
    );

        longint unsigned delta_possible;

        longint unsigned delta_actual;

        longint unsigned delta_suppressed;

        longint unsigned delta_bit_possible;

        longint unsigned delta_bit_actual;

        longint unsigned delta_bit_suppressed;

        longint unsigned expected_actual;


        if (t == null)

            `uvm_fatal(
                "POWER_PROTOCOL",
                "Null power transaction"
            )


        total_samples++;


        check_protocol(
            t.counters_valid(),
            "Invalid power counter sample"
        );


        // First sample or new reset epoch.

        if (previous == null) begin

            skipped_samples++;

            save_previous(t);

            return;

        end


        if (previous.reset_epoch !=
            t.reset_epoch) begin

            skipped_samples++;

            save_previous(t);

            return;

        end


        // =================================
        // General counter checks
        // =================================

        check_protocol(
            t.possible_bank_edges >=
            previous.possible_bank_edges,
            "Possible bank counter decreased"
        );

        check_protocol(
            t.actual_bank_edges >=
            previous.actual_bank_edges,
            "Actual bank counter decreased"
        );

        check_protocol(
            t.suppressed_bank_edges >=
            previous.suppressed_bank_edges,
            "Suppressed bank counter decreased"
        );

        check_protocol(
            t.instruction_count >=
            previous.instruction_count,
            "Instruction counter decreased"
        );

        check_protocol(
            t.possible_bit_edges >=
            previous.possible_bit_edges,
            "Possible bit counter decreased"
        );

        check_protocol(
            t.actual_bit_edges >=
            previous.actual_bit_edges,
            "Actual bit counter decreased"
        );

        check_protocol(
            t.suppressed_bit_edges >=
            previous.suppressed_bit_edges,
            "Suppressed bit counter decreased"
        );


        delta_possible =
            t.possible_bank_edges -
            previous.possible_bank_edges;

        delta_actual =
            t.actual_bank_edges -
            previous.actual_bank_edges;

        delta_suppressed =
            t.suppressed_bank_edges -
            previous.suppressed_bank_edges;


        delta_bit_possible =
            t.possible_bit_edges -
            previous.possible_bit_edges;

        delta_bit_actual =
            t.actual_bit_edges -
            previous.actual_bit_edges;

        delta_bit_suppressed =
            t.suppressed_bit_edges -
            previous.suppressed_bit_edges;


        check_protocol(
            delta_possible ==
            delta_actual + delta_suppressed,
            "Bank edge conservation failure"
        );

        check_protocol(
            delta_bit_possible ==
            delta_bit_actual +
            delta_bit_suppressed,
            "Bit edge conservation failure"
        );


        // =================================
        // Stable HALT verification
        // =================================

        if (
            previous.halt_req === 1'b1 &&
            t.halt_req === 1'b1 &&

            previous.halted === 1'b1 &&
            t.halted === 1'b1 &&

            previous.test_en === 1'b0 &&
            t.test_en === 1'b0
        ) begin

            stable_halt_samples++;


            expected_actual =
                (t.power_mode == 0) ? 4 : 0;


            check_protocol(
                t.current_pc ==
                previous.current_pc,
                "PC changed during stable HALT"
            );

            check_protocol(
                t.instruction_count ==
                previous.instruction_count,
                "Instruction retired during HALT"
            );

            check_protocol(
                delta_possible == 4,
                "Incorrect possible HALT edges"
            );

            check_protocol(
                delta_actual == expected_actual,
                "Incorrect actual HALT edges"
            );

            check_protocol(
                delta_suppressed ==
                4 - expected_actual,
                "Incorrect suppressed HALT edges"
            );

            check_protocol(
                delta_bit_possible == 101,
                "Incorrect possible HALT bit edges"
            );

            check_protocol(
                delta_bit_actual ==
                ((t.power_mode == 0) ? 101 : 0),
                "Incorrect actual HALT bit edges"
            );

            check_protocol(
                t.fault_halted === 1'b0,
                "Unexpected fault during HALT"
            );


            halt_possible_edges +=
                delta_possible;

            halt_actual_edges +=
                delta_actual;

            halt_suppressed_edges +=
                delta_suppressed;

        end


        // =================================
        // Stable TEST_BYPASS verification
        // =================================

        else if (
            previous.halt_req === 1'b1 &&
            t.halt_req === 1'b1 &&

            previous.halted === 1'b1 &&
            t.halted === 1'b1 &&

            previous.test_en === 1'b1 &&
            t.test_en === 1'b1
        ) begin

            stable_bypass_samples++;


            check_protocol(
                t.current_pc ==
                previous.current_pc,
                "PC changed during TEST_BYPASS"
            );

            check_protocol(
                t.instruction_count ==
                previous.instruction_count,
                "Instruction retired during BYPASS"
            );

            check_protocol(
                delta_possible == 4,
                "Incorrect possible BYPASS edges"
            );

            check_protocol(
                delta_actual == 4,
                "Test bypass failed to enable banks"
            );

            check_protocol(
                delta_suppressed == 0,
                "Clock suppressed during BYPASS"
            );

            check_protocol(
                delta_bit_possible == 101,
                "Incorrect possible BYPASS bit edges"
            );

            check_protocol(
                delta_bit_actual == 101,
                "Incomplete BYPASS bit clock delivery"
            );

            check_protocol(
                t.fault_halted === 1'b0,
                "Unexpected fault during BYPASS"
            );


            bypass_possible_edges +=
                delta_possible;

            bypass_actual_edges +=
                delta_actual;

        end


        // =================================
        // Normal execution
        // =================================

        else if (
            previous.halt_req === 1'b0 &&
            t.halt_req === 1'b0 &&

            previous.halted === 1'b0 &&
            t.halted === 1'b0 &&

            previous.test_en === 1'b0 &&
            t.test_en === 1'b0
        ) begin

            run_samples++;


            check_protocol(
                delta_actual <= delta_possible,
                "Actual RUN edges exceed possible"
            );

            check_protocol(
                t.fault_halted === 1'b0,
                "Unexpected fault during RUN"
            );

        end

        else begin

            skipped_samples++;

        end


        save_previous(t);

    endfunction


    // =====================================
    // Preserve previous sample
    // =====================================

    function void save_previous(
        riscv_power_item source
    );

        if (previous == null)

            previous =
                riscv_power_item::
                type_id::create("previous");


        previous.copy(source);

    endfunction


    // =====================================
    // Calculate HALT suppression
    // =====================================

    function real get_halt_suppression();

        if (halt_possible_edges == 0)

            return 0.0;


        return
            100.0 * halt_suppressed_edges /
            halt_possible_edges;

    endfunction


    // =====================================
    // Calculate bypass delivery
    // =====================================

    function real get_bypass_delivery();

        if (bypass_possible_edges == 0)

            return 0.0;


        return
            100.0 * bypass_actual_edges /
            bypass_possible_edges;

    endfunction


    // =====================================
    // Final report
    // =====================================

    virtual function void report_phase(
        uvm_phase phase
    );

        super.report_phase(phase);


        `uvm_info(
            "POWER_PROTOCOL_SUMMARY",
            $sformatf(
                "Samples=%0d Halt=%0d Bypass=%0d Run=%0d Skipped=%0d Checks=%0d Passed=%0d Failed=%0d Halt_Suppression=%0.2f Bypass_Delivery=%0.2f",
                total_samples,
                stable_halt_samples,
                stable_bypass_samples,
                run_samples,
                skipped_samples,
                passed + failed,
                passed,
                failed,
                get_halt_suppression(),
                get_bypass_delivery()
            ),
            UVM_LOW
        )

    endfunction

endclass

`endif
