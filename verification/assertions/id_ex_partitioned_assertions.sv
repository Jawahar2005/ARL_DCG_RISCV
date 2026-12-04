
module id_ex_partitioned_assertions (

    input logic clk,
    input logic rst_n,

    input logic stall,
    input logic flush,

    input logic id_valid,
    input logic id_illegal,

    input logic rs1_en,
    input logic rs2_en,
    input logic imm_en,
    input logic rd_en,

    input logic payload_capture,

    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,
    input logic [31:0] id_imm,
    input logic [4:0] id_rd_addr,

    input logic [31:0] ex_rs1_data,
    input logic [31:0] ex_rs2_data,
    input logic [31:0] ex_imm,
    input logic [4:0] ex_rd_addr,

    input logic [31:0] id_pc,
    input logic [31:0] ex_pc,

    input logic ex_valid,
    input logic ex_illegal,

    input logic ex_reg_write,
    input logic ex_mem_read,
    input logic ex_mem_write,
    input logic ex_branch,
    input logic ex_jump,
    input logic ex_jalr

);

    default clocking cb @(posedge clk);
    endclocking

    default disable iff (!rst_n);

    // =====================================
    // BANK RETENTION ASSERTIONS
    // =====================================

    a_rs1_hold:

    assert property (

        !(payload_capture && rs1_en)

        |=> $stable(ex_rs1_data)

    ) else $error("RS1 retention failed");

    a_rs2_hold:

    assert property (

        !(payload_capture && rs2_en)

        |=> $stable(ex_rs2_data)

    ) else $error("RS2 retention failed");

    a_imm_hold:

    assert property (

        !(payload_capture && imm_en)

        |=> $stable(ex_imm)

    ) else $error("IMM retention failed");

    a_rd_hold:

    assert property (

        !(payload_capture && rd_en)

        |=> $stable(ex_rd_addr)

    ) else $error("RD retention failed");

    // =====================================
    // BANK CAPTURE ASSERTIONS
    // =====================================

    a_rs1_capture:

    assert property (

        (payload_capture && rs1_en)

        |=> ex_rs1_data == $past(id_rs1_data)

    ) else $error("RS1 capture failed");

    a_rs2_capture:

    assert property (

        (payload_capture && rs2_en)

        |=> ex_rs2_data == $past(id_rs2_data)

    ) else $error("RS2 capture failed");

    a_imm_capture:

    assert property (

        (payload_capture && imm_en)

        |=> ex_imm == $past(id_imm)

    ) else $error("IMM capture failed");

    a_rd_capture:

    assert property (

        (payload_capture && rd_en)

        |=> ex_rd_addr == $past(id_rd_addr)

    ) else $error("RD capture failed");

    // =====================================
    // PIPELINE CONTROL ASSERTIONS
    // =====================================

    a_flush:

    assert property (

        flush |=> !ex_valid

    ) else $error("Flush failed");

    a_stall:

    assert property (

        stall && !flush

        |=> $stable({ex_valid,ex_illegal,ex_pc})

    ) else $error("Metadata stall failed");

    a_invalid:

    assert property (

        !stall && !flush && !id_valid

        |=> !ex_valid

    ) else $error("Invalid entry propagated");

    a_metadata:

    assert property (

        id_valid && !stall && !flush

        |=> ex_valid &&
            ex_pc == $past(id_pc)

    ) else $error("Metadata capture failed");

    a_illegal:

    assert property (

        id_valid && id_illegal &&
        !stall && !flush

        |=> ex_valid && ex_illegal &&
            !ex_reg_write &&
            !ex_mem_read &&
            !ex_mem_write &&
            !ex_branch &&
            !ex_jump &&
            !ex_jalr

    ) else $error("Illegal side effect");

    a_invalid_side_effect:

    assert property (

        !ex_valid

        |-> !ex_reg_write &&
            !ex_mem_read &&
            !ex_mem_write &&
            !ex_branch &&
            !ex_jump &&
            !ex_jalr

    ) else $error("Invalid EX side effect");

    // =====================================
    // COVERAGE PROPERTIES
    // =====================================

    c_all_enabled:

    cover property (

        payload_capture &&
        rs1_en && rs2_en && imm_en && rd_en

    );

    c_all_disabled:

    cover property (

        payload_capture &&
        !rs1_en && !rs2_en &&
        !imm_en && !rd_en

    );

    c_stall:

    cover property (stall && !flush);

    c_flush:

    cover property (flush);

    c_flush_over_stall:

    cover property (flush && stall);

    c_wakeup:

    cover property (

        !rs1_en ##1
        (payload_capture && rs1_en)

    );

endmodule

bind id_ex_partitioned
    id_ex_partitioned_assertions
    u_partitioned_assertions (.*);

