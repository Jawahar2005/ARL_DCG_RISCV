`timescale 1ns/1ps

module riscv_uvm_stage7f3_tb #(parameter logic [2:0] MODE = 3'd4, parameter string PROGRAM_FILE = "../programs/hex/rv32i_random_2026.hex");

    import uvm_pkg::*;

    `include "uvm_macros.svh"

    import riscv_uvm_pkg::*;

    // 100 MHz source clock.

    logic clk = 0;

    always #5 clk = ~clk;

    // UVM virtual interface.

    riscv_uvm_if vif(clk);

    // Actual ARL-DCG RISC-V processor.

    riscv_processor_top #(

        .RESET_PC(32'h00000000),

        .IMEM_DEPTH(1024),

        .DMEM_BYTES(4096),

        .INIT_FILE(
           PROGRAM_FILE
        ),

        .POWER_MODE(MODE),

        .ENABLE_POWER_COUNTERS(1'b1)

    ) dut (

        // Processor control.

        .clk(clk),

        .rst_n(vif.rst_n),

        .halt_req(vif.halt_req),

        .test_en(vif.test_en),

        // Processor status.

        .halted(vif.halted),

        .fault_halted(vif.fault_halted),

        .current_pc(vif.current_pc),

        .active_power_mode(vif.active_power_mode),

        // Architectural retirement interface.

        .retire_valid(vif.retire_valid),

        .retire_order(vif.retire_order),

        .retire_pc(vif.retire_pc),

        .retire_instr(vif.retire_instr),

        .retire_next_pc(vif.retire_next_pc),

        .retire_reg_write(vif.retire_reg_write),

        .retire_rd(vif.retire_rd),

        .retire_rd_data(vif.retire_rd_data),

        .retire_mem_read(vif.retire_mem_read),

        .retire_mem_write(vif.retire_mem_write),

        .retire_mem_addr(vif.retire_mem_addr),

        .retire_mem_wdata(vif.retire_mem_wdata),

        .retire_mem_rdata(vif.retire_mem_rdata),

        .retire_mem_rmask(vif.retire_mem_rmask),

        .retire_mem_wmask(vif.retire_mem_wmask),

        // Performance counters.

        .cycle_count(vif.cycle_count),

        .instruction_count(vif.instruction_count),

        .stall_count(vif.stall_count),

        .redirect_count(vif.redirect_count),

        // Clock-gating bank counters.

        .possible_bank_edges(vif.possible_bank_edges),

        .actual_bank_edges(vif.actual_bank_edges),

        .suppressed_bank_edges(vif.suppressed_bank_edges),

        // Weighted clock-gating bit counters.

        .possible_bit_edges(vif.possible_bit_edges),

        .actual_bit_edges(vif.actual_bit_edges),

        .suppressed_bit_edges(vif.suppressed_bit_edges)

    );

    // Initialize interface and launch UVM.

    initial begin

        vif.rst_n = 1;

        vif.halt_req = 0;

        vif.test_en = 0;


        vif.rst_n = 0;

        uvm_config_db#(virtual riscv_uvm_if)::set(
            null,
            "uvm_test_top",
            "vif",
            vif
        );

        run_test("riscv_uvm_stage7f3_test");

    end

    // Simulation watchdog.

    initial begin

        #100000ns;

        $fatal(1, "UVM Stage 3 simulation timeout");

    end

endmodule
