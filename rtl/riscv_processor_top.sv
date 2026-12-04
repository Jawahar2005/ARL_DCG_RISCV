`timescale 1ns/1ps

module riscv_processor_top #(

    parameter logic [31:0] RESET_PC = 32'h00000000,

    parameter int IMEM_DEPTH = 1024,

    parameter int DMEM_BYTES = 4096,

    parameter string INIT_FILE = "",

    parameter logic [2:0] POWER_MODE = 3'd4,

    parameter bit ENABLE_POWER_COUNTERS = 1'b1

)(

    // Processor control.

    input logic clk,
    input logic rst_n,
    input logic halt_req,
    input logic test_en,

    // Processor status.

    output wire halted,
    output wire fault_halted,

    output wire [31:0] current_pc,

    output wire [2:0] active_power_mode,

    // Architectural retirement interface.

    output wire retire_valid,

    output wire [63:0] retire_order,

    output wire [31:0] retire_pc,
    output wire [31:0] retire_instr,
    output wire [31:0] retire_next_pc,

    output wire retire_reg_write,

    output wire [4:0] retire_rd,

    output wire [31:0] retire_rd_data,

    output wire retire_mem_read,
    output wire retire_mem_write,

    output wire [31:0] retire_mem_addr,
    output wire [31:0] retire_mem_wdata,
    output wire [31:0] retire_mem_rdata,

    output wire [3:0] retire_mem_rmask,
    output wire [3:0] retire_mem_wmask,

    // Performance counters.

    output wire [63:0] cycle_count,
    output wire [63:0] instruction_count,
    output wire [63:0] stall_count,
    output wire [63:0] redirect_count,

    // Clock-gating bank counters.

    output wire [63:0] possible_bank_edges,
    output wire [63:0] actual_bank_edges,
    output wire [63:0] suppressed_bank_edges,

    // Weighted clock-gating bit counters.

    output wire [63:0] possible_bit_edges,
    output wire [63:0] actual_bit_edges,
    output wire [63:0] suppressed_bit_edges

);

    assign active_power_mode = POWER_MODE;

    // Processor configuration validation.

    // synthesis translate_off

    initial begin

        if (POWER_MODE > 3'd4)
            $fatal(1, "Invalid POWER_MODE");

        if (IMEM_DEPTH <= 0)
            $fatal(1, "Invalid IMEM_DEPTH");

        if (DMEM_BYTES < 4 ||
            (DMEM_BYTES % 4) != 0)
            $fatal(1, "Invalid DMEM_BYTES");

        if (RESET_PC[1:0] != 2'b00)
            $fatal(1, "Unaligned RESET_PC");

    end

    // synthesis translate_on

    // Integrated low-power processor.

    riscv_core_low_power #(

        .RESET_PC(RESET_PC),

        .IMEM_DEPTH(IMEM_DEPTH),

        .DMEM_BYTES(DMEM_BYTES),

        .INIT_FILE(INIT_FILE),

        .POWER_MODE(POWER_MODE),

        .ENABLE_POWER_COUNTERS(
            ENABLE_POWER_COUNTERS
        )

    ) u_core (

        .clk(clk),
        .rst_n(rst_n),
        .halt_req(halt_req),
        .test_en(test_en),

        .halted(halted),
        .fault_halted(fault_halted),

        .current_pc(current_pc),

        .retire_valid(retire_valid),

        .retire_order(retire_order),

        .retire_pc(retire_pc),
        .retire_instr(retire_instr),
        .retire_next_pc(retire_next_pc),

        .retire_reg_write(retire_reg_write),

        .retire_rd(retire_rd),

        .retire_rd_data(retire_rd_data),

        .retire_mem_read(retire_mem_read),
        .retire_mem_write(retire_mem_write),

        .retire_mem_addr(retire_mem_addr),
        .retire_mem_wdata(retire_mem_wdata),
        .retire_mem_rdata(retire_mem_rdata),

        .retire_mem_rmask(retire_mem_rmask),
        .retire_mem_wmask(retire_mem_wmask),

        .cycle_count(cycle_count),
        .instruction_count(instruction_count),
        .stall_count(stall_count),
        .redirect_count(redirect_count),

        .possible_bank_edges(
            possible_bank_edges
        ),

        .actual_bank_edges(
            actual_bank_edges
        ),

        .suppressed_bank_edges(
            suppressed_bank_edges
        ),

        .possible_bit_edges(
            possible_bit_edges
        ),

        .actual_bit_edges(
            actual_bit_edges
        ),

        .suppressed_bit_edges(
            suppressed_bit_edges
        )

    );

endmodule
