`ifndef RISCV_POWER_MONITOR_SVH
`define RISCV_POWER_MONITOR_SVH

class riscv_power_monitor extends uvm_monitor;

    `uvm_component_utils(riscv_power_monitor)

    virtual riscv_uvm_if vif;

    uvm_analysis_port #(riscv_power_item) ap;

    int unsigned packet_count = 0;
    int unsigned reset_epoch = 0;

    bit in_reset = 0;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual riscv_uvm_if)::get(
            this, "", "vif", vif
        ))
            `uvm_fatal("PWR_MON_CFG", "Virtual interface missing")

    endfunction

    virtual task run_phase(uvm_phase phase);

        riscv_power_item item;

        forever begin

            @(vif.mon_cb);

            if (vif.mon_cb.rst_n === 1'b0) begin

                if (!in_reset)
                    reset_epoch++;

                in_reset = 1;

            end

            else if (vif.mon_cb.rst_n === 1'b1) begin

                in_reset = 0;

                item = riscv_power_item::type_id::create(
                    "power_item"
                );

                item.power_mode =
                    vif.mon_cb.active_power_mode;

                item.rst_n = vif.mon_cb.rst_n;
                item.halt_req = vif.mon_cb.halt_req;
                item.test_en = vif.mon_cb.test_en;

                item.halted = vif.mon_cb.halted;
                item.fault_halted = vif.mon_cb.fault_halted;

                item.current_pc = vif.mon_cb.current_pc;

                item.cycle_count =
                    vif.mon_cb.cycle_count;

                item.instruction_count =
                    vif.mon_cb.instruction_count;

                item.stall_count =
                    vif.mon_cb.stall_count;

                item.redirect_count =
                    vif.mon_cb.redirect_count;

                item.possible_bank_edges =
                    vif.mon_cb.possible_bank_edges;

                item.actual_bank_edges =
                    vif.mon_cb.actual_bank_edges;

                item.suppressed_bank_edges =
                    vif.mon_cb.suppressed_bank_edges;

                item.possible_bit_edges =
                    vif.mon_cb.possible_bit_edges;

                item.actual_bit_edges =
                    vif.mon_cb.actual_bit_edges;

                item.suppressed_bit_edges =
                    vif.mon_cb.suppressed_bit_edges;

                item.reset_epoch = reset_epoch;
                item.sample_time = $time;

                if (!item.counters_valid())
                    `uvm_error("PWR_MON", "Invalid power counters")

                packet_count++;

                ap.write(item);

            end

            else
                `uvm_error("PWR_MON", "Unknown reset signal")

        end

    endtask

    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info("PWR_MON_SUMMARY",
            $sformatf(
                "Packets=%0d Reset_epochs=%0d",
                packet_count,
                reset_epoch
            ),
            UVM_LOW
        )

    endfunction

endclass

`endif
