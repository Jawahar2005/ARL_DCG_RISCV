`timescale 1ns/1ps

module riscv_uvm_stage2_tb;

    import uvm_pkg::*;

    `include "uvm_macros.svh"

    import riscv_uvm_pkg::*;

    logic clk = 0;

    always #5 clk = ~clk;

    riscv_uvm_if vif(clk);

    initial begin

        // Initial interface state before driver ownership.

        vif.rst_n = 0;
        vif.halt_req = 0;
        vif.test_en = 0;

        uvm_config_db#(virtual riscv_uvm_if)::set(
            null,
            "uvm_test_top",
            "vif",
            vif
        );

        run_test("riscv_uvm_stage2_test");

    end

    // Watchdog.

    initial begin

        #200000ns;

        $fatal(1, "UVM Stage 2 simulation timeout");

    end

endmodule
