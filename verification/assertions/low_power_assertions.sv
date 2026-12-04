
`timescale 1ns/1ps

module low_power_assertions (

    input logic clk,
    input logic rst_n,

    input logic rs1_en,
    input logic rs2_en,
    input logic imm_en,
    input logic rd_en,

    input logic [31:0] ex_rs1_data,
    input logic [31:0] ex_rs2_data,
    input logic [31:0] ex_imm,
    input logic [4:0]  ex_rd,

    input logic [31:0] ex_pc,
    input logic [31:0] ex_instruction,

    input logic ex_valid,
    input logic ex_fault,
    input logic ex_commit,

    input logic id_ex_stall,
    input logic id_ex_flush,

    input logic halted,

    input logic retire_valid,
    input logic retire_reg_write,
    input logic [4:0] retire_rd,

    input logic retire_mem_read,
    input logic retire_mem_write

);

    default clocking cb @(posedge clk);
    endclocking

    default disable iff (!rst_n);

    // =====================================
    // PAYLOAD DATA RETENTION
    // =====================================

    SVA_01_RS1_RETENTION:
        assert property (
            !rs1_en |=> $stable(ex_rs1_data)
        )
        else $error("SVA_01: RS1 retention failure");

    SVA_02_RS2_RETENTION:
        assert property (
            !rs2_en |=> $stable(ex_rs2_data)
        )
        else $error("SVA_02: RS2 retention failure");

    SVA_03_IMM_RETENTION:
        assert property (
            !imm_en |=> $stable(ex_imm)
        )
        else $error("SVA_03: IMM retention failure");

    SVA_04_RD_RETENTION:
        assert property (
            !rd_en |=> $stable(ex_rd)
        )
        else $error("SVA_04: RD retention failure");

    // =====================================
    // ARCHITECTURAL SAFETY
    // =====================================

    SVA_05_HALT:
        assert property (
            halted |-> !retire_valid
        )
        else $error("SVA_05: Retirement during halt");

    SVA_06_FAULT:
        assert property (
            ex_fault |-> !retire_valid
        )
        else $error("SVA_06: Faulting instruction retired");

    SVA_07_X0:
        assert property (
            retire_reg_write |-> (retire_rd != 5'd0)
        )
        else $error("SVA_07: Illegal x0 write");

    SVA_08_VALID:
        assert property (
            retire_valid |-> ex_valid
        )
        else $error("SVA_08: Invalid instruction retired");

    SVA_09_MEMORY_COMMIT:
        assert property (
            retire_mem_write |->
                (ex_commit && retire_valid && !ex_fault)
        )
        else $error("SVA_09: Invalid store retirement");

    SVA_10_MEMORY_EXCLUSIVE:
        assert property (
            !(retire_mem_read && retire_mem_write)
        )
        else $error("SVA_10: Simultaneous load and store");

    // =====================================
    // PIPELINE SAFETY
    // =====================================

    SVA_11_STALL_RETENTION:
        assert property (
            (id_ex_stall && !id_ex_flush) |=>
                $stable({
                    ex_valid,
                    ex_pc,
                    ex_instruction,
                    ex_rs1_data,
                    ex_rs2_data,
                    ex_imm,
                    ex_rd
                })
        )
        else $error("SVA_11: Pipeline changed during stall");

    SVA_12_FLUSH:
        assert property (
            id_ex_flush |=> !ex_valid
        )
        else $error("SVA_12: Pipeline flush failure");

    // =====================================
    // ASSERTION SCENARIO COVERAGE
    // =====================================

    COV_RS1_GATED:
        cover property (!rs1_en);

    COV_RS2_GATED:
        cover property (!rs2_en);

    COV_IMM_GATED:
        cover property (!imm_en);

    COV_RD_GATED:
        cover property (!rd_en);

    COV_RS1_WAKEUP:
        cover property (!rs1_en ##1 rs1_en);

    COV_RS2_WAKEUP:
        cover property (!rs2_en ##1 rs2_en);

    COV_IMM_WAKEUP:
        cover property (!imm_en ##1 imm_en);

    COV_RD_WAKEUP:
        cover property (!rd_en ##1 rd_en);

    COV_PIPELINE_STALL:
        cover property (id_ex_stall);

    COV_PIPELINE_FLUSH:
        cover property (id_ex_flush);

    COV_RETIREMENT:
        cover property (retire_valid);

    COV_LOAD:
        cover property (retire_mem_read);

    COV_STORE:
        cover property (retire_mem_write);

    COV_FAULT:
        cover property (ex_fault);

    COV_HALT:
        cover property (halted);

endmodule

