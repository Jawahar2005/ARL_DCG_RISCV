
module data_change_detector (

    // Incoming ID-stage payloads

    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,
    input logic [31:0] id_imm,
    input logic [31:0] id_pc,
    input logic [4:0]  id_rd_addr,

    // Currently stored EX-stage payloads

    input logic [31:0] ex_rs1_data,
    input logic [31:0] ex_rs2_data,
    input logic [31:0] ex_imm,
    input logic [31:0] ex_pc,
    input logic [4:0]  ex_rd_addr,

    // Individual data change outputs

    output logic rs1_changed,
    output logic rs2_changed,
    output logic imm_changed,
    output logic pc_changed,
    output logic rd_changed,

    output logic store_data_changed,

    // Packed resource change mask

    output logic [8:0] data_change_mask

);

    // =====================================
    // 1. SOURCE OPERAND COMPARATORS
    // =====================================

    assign rs1_changed =

        |(id_rs1_data ^ ex_rs1_data);

    assign rs2_changed =

        |(id_rs2_data ^ ex_rs2_data);

    // =====================================
    // 2. IMMEDIATE COMPARATOR
    // =====================================

    assign imm_changed =

        |(id_imm ^ ex_imm);

    // =====================================
    // 3. PC PAYLOAD COMPARATOR
    // =====================================

    assign pc_changed =

        |(id_pc ^ ex_pc);

    // =====================================
    // 4. DESTINATION REGISTER COMPARATOR
    // =====================================

    assign rd_changed =

        |(id_rd_addr ^ ex_rd_addr);

    // =====================================
    // 5. STORE DATA COMPARATOR
    // =====================================

    // Store data shares the RS2 operand bank.
    // Reuse the existing comparison result.

    assign store_data_changed = rs2_changed;

    // =====================================
    // 6. PACKED DATA CHANGE MASK
    // =====================================

    assign data_change_mask = {

        rs1_changed,         // Bit 8
        rs2_changed,         // Bit 7
        imm_changed,         // Bit 6
        pc_changed,          // Bit 5
        rd_changed,          // Bit 4

        1'b1,                // Bit 3: ALU
        1'b1,                // Bit 2: Branch
        1'b1,                // Bit 1: Memory

        store_data_changed   // Bit 0

    };

endmodule

