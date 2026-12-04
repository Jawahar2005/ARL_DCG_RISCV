`timescale 1ns/1ps

package riscv_uvm_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import rv32i_reference_pkg::*;

    // Stage 1: Transactions.

    `include "riscv_control_item.svh"
    `include "riscv_random_power_item.svh"
    `include "riscv_retire_item.svh"
    `include "riscv_power_item.svh"

    // Stage 2: Stimulus infrastructure.

    `include "riscv_sequencer.svh"
    `include "riscv_driver.svh"

    `include "riscv_reset_sequence.svh"
    `include "riscv_run_sequence.svh"
    `include "riscv_halt_sequence.svh"
    `include "riscv_bypass_sequence.svh"
    `include "riscv_random_control_sequence.svh"

    // Stage 3: Monitoring infrastructure.

    `include "riscv_retire_monitor.svh"
    `include "riscv_power_monitor.svh"
    `include "riscv_agent_config.svh"
    `include "riscv_agent.svh"

    // Verification tests.

    `include "riscv_uvm_stage2_test.svh"
    `include "riscv_stage3_subscriber.svh"
    `include "riscv_uvm_stage3_test.svh"
	
    `include "riscv_scoreboard.svh"
    `include "riscv_scoreboard_config.svh"
    `include "riscv_random_program_config.svh"
    `include "riscv_generic_scoreboard.svh"
    `include "riscv_uvm_stage4_test.svh"

    `include "riscv_instruction_coverage.svh"
    `include "riscv_power_coverage.svh"
    `include "riscv_coverage_collector.svh"
    `include "riscv_memory_cross_coverage.svh"
    `include "riscv_memory_coverage_subscriber.svh"


    `include "riscv_uvm_stage5_test.svh"


    `include "riscv_env_config.svh"
    `include "riscv_uvm_env.svh"
    `include "riscv_base_test.svh"
    `include "riscv_uvm_stage6_test.svh"


    `include "riscv_uvm_stage7a_test.svh"


    `include "riscv_uvm_stage7b_test.svh"


    `include "riscv_random_power_sequence.svh"

    `include "riscv_uvm_stage7d2_test.svh"


    `include "riscv_power_protocol_subscriber.svh"

    `include "riscv_uvm_stage7d3_test.svh"

    `include "riscv_dependency_coverage.svh"
    `include "riscv_dependency_subscriber.svh"
    `include "riscv_uvm_stage7e4_test.svh"
    `include "riscv_uvm_stage7f2_test.svh"
    `include "riscv_execution_subscriber.svh"
    `include "riscv_uvm_stage7f3_test.svh"
    `include "riscv_uvm_stage7g2_test.svh"
endpackage
