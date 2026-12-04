
`timescale 1ns/1ps

interface riscv_uvm_if(input logic clk);

    // ==========================================
    // SYSTEM CONTROL
    // ==========================================

    logic rst_n;
    logic halt_req;
    logic test_en;

    // ==========================================
    // PROCESSOR STATUS
    // ==========================================

    logic halted;
    logic fault_halted;

    logic [31:0] current_pc;
    logic [2:0] active_power_mode;

    // ==========================================
    // ARCHITECTURAL RETIREMENT
    // ==========================================

    logic retire_valid;

    logic [63:0] retire_order;

    logic [31:0] retire_pc;
    logic [31:0] retire_instr;
    logic [31:0] retire_next_pc;

    // Register write information.

    logic retire_reg_write;

    logic [4:0] retire_rd;

    logic [31:0] retire_rd_data;

    // Memory access information.

    logic retire_mem_read;
    logic retire_mem_write;

    logic [31:0] retire_mem_addr;
    logic [31:0] retire_mem_wdata;
    logic [31:0] retire_mem_rdata;

    logic [3:0] retire_mem_rmask;
    logic [3:0] retire_mem_wmask;

    // ==========================================
    // PERFORMANCE COUNTERS
    // ==========================================

    logic [63:0] cycle_count;
    logic [63:0] instruction_count;
    logic [63:0] stall_count;
    logic [63:0] redirect_count;

    // ==========================================
    // CLOCK-GATING COUNTERS
    // ==========================================

    logic [63:0] possible_bank_edges;
    logic [63:0] actual_bank_edges;
    logic [63:0] suppressed_bank_edges;

    logic [63:0] possible_bit_edges;
    logic [63:0] actual_bit_edges;
    logic [63:0] suppressed_bit_edges;

    // ==========================================
    // DRIVER CLOCKING BLOCK
    // ==========================================

    clocking drv_cb @(negedge clk);

        default input #1step output #1ns;

        output rst_n;
        output halt_req;
        output test_en;

        input halted;
        input fault_halted;

        input current_pc;
        input instruction_count;

    endclocking

    // ==========================================
    // MONITOR CLOCKING BLOCK
    // ==========================================

    clocking mon_cb @(posedge clk);

        default input #1step;

        input rst_n;
        input halt_req;
        input test_en;

        input halted;
        input fault_halted;

        input current_pc;
        input active_power_mode;

        input retire_valid;
        input retire_order;

        input retire_pc;
        input retire_instr;
        input retire_next_pc;

        input retire_reg_write;
        input retire_rd;
        input retire_rd_data;

        input retire_mem_read;
        input retire_mem_write;

        input retire_mem_addr;
        input retire_mem_wdata;
        input retire_mem_rdata;

        input retire_mem_rmask;
        input retire_mem_wmask;

        input cycle_count;
        input instruction_count;
        input stall_count;
        input redirect_count;

        input possible_bank_edges;
        input actual_bank_edges;
        input suppressed_bank_edges;

        input possible_bit_edges;
        input actual_bit_edges;
        input suppressed_bit_edges;

    endclocking

    // ==========================================
    // DRIVER AND MONITOR MODPORTS
    // ==========================================

    modport DRIVER (

        clocking drv_cb,

        input clk

    );

    modport MONITOR (

        clocking mon_cb,

        input clk

    );

    // ==========================================
    // DUT MODPORT
    // ==========================================

    modport DUT (

        input clk,
        input rst_n,
        input halt_req,
        input test_en,

        output halted,
        output fault_halted,

        output current_pc,
        output active_power_mode,

        output retire_valid,
        output retire_order,

        output retire_pc,
        output retire_instr,
        output retire_next_pc,

        output retire_reg_write,
        output retire_rd,
        output retire_rd_data,

        output retire_mem_read,
        output retire_mem_write,

        output retire_mem_addr,
        output retire_mem_wdata,
        output retire_mem_rdata,

        output retire_mem_rmask,
        output retire_mem_wmask,

        output cycle_count,
        output instruction_count,
        output stall_count,
        output redirect_count,

        output possible_bank_edges,
        output actual_bank_edges,
        output suppressed_bank_edges,

        output possible_bit_edges,
        output actual_bit_edges,
        output suppressed_bit_edges

    );

endinterface

