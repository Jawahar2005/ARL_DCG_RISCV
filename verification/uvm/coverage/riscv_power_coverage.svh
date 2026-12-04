`ifndef RISCV_POWER_COVERAGE_SVH
`define RISCV_POWER_COVERAGE_SVH

class riscv_power_coverage extends uvm_object;

    `uvm_object_utils(riscv_power_coverage)

    riscv_power_item previous;

    int unsigned total_samples = 0;
    int unsigned activity_samples = 0;

    int unsigned run_samples = 0;
    int unsigned halt_samples = 0;
    int unsigned bypass_samples = 0;

    int unsigned resume_events = 0;
    int unsigned halt_events = 0;

    int unsigned invalid_samples = 0;

    bit state_seen[3];


    covergroup power_state_cg with function sample(
        int mode,
        int state
    );

        option.per_instance = 1;

        cp_mode: coverpoint mode {
            bins modes[] = {[0:4]};
        }

        cp_state: coverpoint state {

            bins running = {0};
            bins halted = {1};
            bins bypass = {2};

        }

        state_mode_cross:
            cross cp_mode, cp_state;

    endgroup


    covergroup activity_cg with function sample(
        int mode,
        int active_banks
    );

        option.per_instance = 1;

        cp_mode: coverpoint mode {
            bins modes[] = {[0:4]};
        }

        cp_active_banks: coverpoint active_banks {
            bins bank_counts[] = {[0:4]};
        }

        bank_mode_cross:
    cross cp_mode, cp_active_banks {

        // D0: Ungated baseline.
        ignore_bins baseline_gating =
            binsof(cp_mode) intersect {0} &&
            binsof(cp_active_banks)
                intersect {[0:3]};

        // D1: All-or-none conventional gating.
        illegal_bins conventional_partial_gating =
            binsof(cp_mode) intersect {1} &&
            binsof(cp_active_banks)
                intersect {[1:3]};

    }

    endgroup


    covergroup transition_cg with function sample(
        int state
    );

        option.per_instance = 1;

        cp_transition: coverpoint state {

            bins run_to_halt = (0 => 1);

            bins halt_to_run = (1 => 0);

            bins halt_to_bypass = (1 => 2);

            bins bypass_to_run = (2 => 0);

            bins bypass_to_halt = (2 => 1);

        }

    endgroup


    function new(
        string name = "riscv_power_coverage"
    );

        super.new(name);

        power_state_cg = new();
        activity_cg = new();
        transition_cg = new();

    endfunction


    function int get_state(
        riscv_power_item item
    );

        if (item.halt_req && item.test_en)
            return 2;

        if (item.halt_req)
            return 1;

        return 0;

    endfunction


    function void sample_packet(
        riscv_power_item item
    );

        int state;
        int previous_state;

        logic [63:0] delta_possible;
        logic [63:0] delta_actual;

        if (item == null)
            return;

        total_samples++;

        if (!item.counters_valid()) begin

            invalid_samples++;

            `uvm_error(
                "POWER_COV",
                "Invalid power counter transaction"
            )

            return;

        end

        state = get_state(item);

        state_seen[state] = 1;

        case (state)

            0: run_samples++;

            1: halt_samples++;

            2: bypass_samples++;

        endcase

        power_state_cg.sample(
            int'(item.power_mode),
            state
        );

        transition_cg.sample(state);

        if (previous != null) begin

            if (previous.reset_epoch ==
                item.reset_epoch) begin

                previous_state =
                    get_state(previous);

                if (previous_state == 0 &&
                    state == 1)

                    halt_events++;

                if (previous_state != 0 &&
                    state == 0)

                    resume_events++;

                if (
                    item.possible_bank_edges >=
                    previous.possible_bank_edges &&

                    item.actual_bank_edges >=
                    previous.actual_bank_edges
                ) begin

                    delta_possible =
                        item.possible_bank_edges -
                        previous.possible_bank_edges;

                    delta_actual =
                        item.actual_bank_edges -
                        previous.actual_bank_edges;

                    if (delta_possible == 4 &&
                        delta_actual <= 4) begin

                        activity_samples++;

                        activity_cg.sample(
                            int'(item.power_mode),
                            int'(delta_actual)
                        );

                    end

                end

            end

        end

        previous = riscv_power_item::type_id::create(
            "previous"
        );

        previous.copy(item);

    endfunction


    function int unsigned get_state_count();

        int unsigned count;

        count = 0;

        foreach (state_seen[i])

            if (state_seen[i])
                count++;

        return count;

    endfunction


    function void print_summary();

        $display("====================================");
        $display(" POWER COVERAGE SUMMARY");
        $display("====================================");

        $display("Power samples    : %0d",
            total_samples);

        $display("Activity samples : %0d",
            activity_samples);

        $display("Run samples      : %0d",
            run_samples);

        $display("Halt samples     : %0d",
            halt_samples);

        $display("Bypass samples   : %0d",
            bypass_samples);

        $display("Halt events      : %0d",
            halt_events);

        $display("Resume events    : %0d",
            resume_events);

        $display("Operating states : %0d / 3",
            get_state_count());

        $display("Invalid samples  : %0d",
            invalid_samples);

    endfunction

endclass

`endif
