`ifndef RISCV_DRIVER_SVH
`define RISCV_DRIVER_SVH

class riscv_driver extends uvm_driver #(riscv_control_item);

    `uvm_component_utils(riscv_driver)

    virtual riscv_uvm_if vif;

    int unsigned transactions_driven = 0;
    int unsigned total_driven_cycles = 0;

    int unsigned reset_transactions = 0;
    int unsigned run_transactions = 0;
    int unsigned halt_transactions = 0;
    int unsigned bypass_transactions = 0;

    function new(
        string name,
        uvm_component parent
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual riscv_uvm_if)::get(
            this, "", "vif", vif
        ))
            `uvm_fatal("DRV_CFG", "Virtual interface not found")

    endfunction

    virtual task run_phase(uvm_phase phase);

        riscv_control_item item;

        forever begin

            seq_item_port.get_next_item(item);

            if (item == null)
                `uvm_fatal("DRV_ITEM", "Null control item")

            drive_item(item);

            transactions_driven++;

            seq_item_port.item_done();

        end

    endtask

    virtual task drive_item(riscv_control_item item);

        logic reset_value;
        logic halt_value;
        logic test_value;

        if (item.duration_cycles == 0)
            `uvm_fatal("DRV_DURATION", "Zero duration")

        case (item.operation)

            CTRL_RESET: begin
                reset_value = 0;
                halt_value = 0;
                test_value = 0;
                reset_transactions++;
            end

            CTRL_RUN: begin
                reset_value = 1;
                halt_value = 0;
                test_value = 0;
                run_transactions++;
            end

            CTRL_HALT: begin
                reset_value = 1;
                halt_value = 1;
                test_value = 0;
                halt_transactions++;
            end

            CTRL_TEST_BYPASS: begin
                reset_value = 1;
                halt_value = 1;
                test_value = 1;
                bypass_transactions++;
            end

            default:
                `uvm_fatal("DRV_OP", "Unsupported operation")

        endcase

        // Drive during the falling-edge clocking block.

        @(vif.drv_cb);

        vif.drv_cb.rst_n <= reset_value;
        vif.drv_cb.halt_req <= halt_value;
        vif.drv_cb.test_en <= test_value;

        // Count exactly the requested rising edges.

        repeat (item.duration_cycles)
            @(vif.mon_cb);

        total_driven_cycles += item.duration_cycles;

        `uvm_info(
            "DRV",
            item.convert2string(),
            UVM_HIGH
        )

    endtask

    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info("DRV_SUMMARY",
            $sformatf(
                "Transactions=%0d Cycles=%0d Reset=%0d Run=%0d Halt=%0d Bypass=%0d",
                transactions_driven,
                total_driven_cycles,
                reset_transactions,
                run_transactions,
                halt_transactions,
                bypass_transactions
            ),
            UVM_LOW
        )

    endfunction

endclass

`endif
