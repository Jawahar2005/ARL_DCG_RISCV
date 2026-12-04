
module operand_isolation_unit (

    // Mode control from APMU
    input logic isolation_en,

    // EX-stage qualification
    input logic ex_valid,
    input logic ex_illegal,

    input logic [8:0] ex_resource_mask,

    // ALU inputs after operand selection
    input logic [31:0] alu_a_in,
    input logic [31:0] alu_b_in,
    input logic [3:0] alu_ctrl_in,

    // Branch unit inputs
    input logic [31:0] branch_rs1_in,
    input logic [31:0] branch_rs2_in,
    input logic [31:0] branch_pc_in,
    input logic [31:0] branch_imm_in,
    input logic [2:0] branch_funct3_in,

    // Data memory inputs
    input logic [31:0] mem_addr_in,
    input logic [31:0] store_data_in,

    // Isolated ALU inputs
    output logic [31:0] alu_a_out,
    output logic [31:0] alu_b_out,
    output logic [3:0] alu_ctrl_out,

    // Isolated branch inputs
    output logic [31:0] branch_rs1_out,
    output logic [31:0] branch_rs2_out,
    output logic [31:0] branch_pc_out,
    output logic [31:0] branch_imm_out,
    output logic [2:0] branch_funct3_out,

    // Isolated memory inputs
    output logic [31:0] mem_addr_out,
    output logic [31:0] store_data_out,

    // Resource activity diagnostics
    output logic alu_active,
    output logic branch_active,
    output logic mem_active,
    output logic store_active,

    // Isolation diagnostics
    output logic [3:0] isolated_mask

);

    logic ex_legal_valid;

    // =====================================
    // 1. EXECUTION QUALIFICATION
    // =====================================

    assign ex_legal_valid =

        ex_valid && !ex_illegal;

    // =====================================
    // 2. RESOURCE ACTIVITY DETECTION
    // =====================================

    assign alu_active =

        ex_legal_valid &&
        ex_resource_mask[3];

    assign branch_active =

        ex_legal_valid &&
        ex_resource_mask[2];

    assign mem_active =

        ex_legal_valid &&
        ex_resource_mask[1];

    assign store_active =

        mem_active &&
        ex_resource_mask[0];

    // =====================================
    // 3. ALU OPERAND ISOLATION
    // =====================================

    assign alu_a_out =

        (!isolation_en || alu_active) ?

        alu_a_in : 32'd0;

    assign alu_b_out =

        (!isolation_en || alu_active) ?

        alu_b_in : 32'd0;

    assign alu_ctrl_out =

        (!isolation_en || alu_active) ?

        alu_ctrl_in : 4'd0;

    // =====================================
    // 4. BRANCH OPERAND ISOLATION
    // =====================================

    assign branch_rs1_out =

        (!isolation_en || branch_active) ?

        branch_rs1_in : 32'd0;

    assign branch_rs2_out =

        (!isolation_en || branch_active) ?

        branch_rs2_in : 32'd0;

    assign branch_pc_out =

        (!isolation_en || branch_active) ?

        branch_pc_in : 32'd0;

    assign branch_imm_out =

        (!isolation_en || branch_active) ?

        branch_imm_in : 32'd0;

    assign branch_funct3_out =

        (!isolation_en || branch_active) ?

        branch_funct3_in : 3'd0;

    // =====================================
    // 5. MEMORY ADDRESS ISOLATION
    // =====================================

    assign mem_addr_out =

        (!isolation_en || mem_active) ?

        mem_addr_in : 32'd0;

    // =====================================
    // 6. STORE DATA ISOLATION
    // =====================================

    assign store_data_out =

        (!isolation_en || store_active) ?

        store_data_in : 32'd0;

    // =====================================
    // 7. ISOLATION STATUS
    // =====================================

    // Bit 3 = ALU
    // Bit 2 = Branch
    // Bit 1 = Memory address
    // Bit 0 = Store data

    assign isolated_mask =

        isolation_en ?

        {

            !alu_active,
            !branch_active,
            !mem_active,
            !store_active

        } : 4'b0000;

endmodule

