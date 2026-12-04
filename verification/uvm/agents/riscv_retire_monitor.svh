`ifndef RISCV_RETIRE_MONITOR_SVH
`define RISCV_RETIRE_MONITOR_SVH

class riscv_retire_monitor extends uvm_monitor;

    `uvm_component_utils(riscv_retire_monitor)

    virtual riscv_uvm_if vif;

    uvm_analysis_port #(riscv_retire_item) ap;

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
            `uvm_fatal("RET_MON_CFG", "Virtual interface missing")

    endfunction

    virtual task run_phase(uvm_phase phase);

        riscv_retire_item item;

        forever begin

            @(vif.mon_cb);

            if (vif.mon_cb.rst_n === 1'b0) begin

                if (!in_reset)
                    reset_epoch++;

                in_reset = 1;

            end

            else if (vif.mon_cb.rst_n === 1'b1) begin

                in_reset = 0;

                if ($isunknown(vif.mon_cb.retire_valid))
                    `uvm_error("RET_MON", "Unknown retire_valid")

                if (vif.mon_cb.retire_valid === 1'b1) begin

                    item = riscv_retire_item::type_id::create(
                        "retire_item"
                    );

                    item.valid =
                        vif.mon_cb.retire_valid;

                    item.order =
                        vif.mon_cb.retire_order;

                    item.pc =
                        vif.mon_cb.retire_pc;

                    item.instr =
                        vif.mon_cb.retire_instr;

                    item.next_pc =
                        vif.mon_cb.retire_next_pc;

                    item.reg_write =
                        vif.mon_cb.retire_reg_write;

                    item.rd =
                        vif.mon_cb.retire_rd;

                    item.rd_data =
                        vif.mon_cb.retire_rd_data;

                    item.mem_read =
                        vif.mon_cb.retire_mem_read;

                    item.mem_write =
                        vif.mon_cb.retire_mem_write;

                    item.mem_addr =
                        vif.mon_cb.retire_mem_addr;

                    item.mem_wdata =
                        vif.mon_cb.retire_mem_wdata;

                    item.mem_rdata =
                        vif.mon_cb.retire_mem_rdata;

                    item.mem_rmask =
                        vif.mon_cb.retire_mem_rmask;

                    item.mem_wmask =
                        vif.mon_cb.retire_mem_wmask;

                    item.power_mode =
                        vif.mon_cb.active_power_mode;

                    item.reset_epoch = reset_epoch;
                    item.sample_time = $time;

                    if (item.has_unknown())
                        `uvm_error("RET_MON",
                            "Unknown retirement packet fields")

                    packet_count++;

                    ap.write(item);

                end

            end

            else
                `uvm_error("RET_MON", "Unknown reset signal")

        end

    endtask

    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info("RET_MON_SUMMARY",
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
