
module forwarding_unit (

    // Decode-stage instruction status
    input logic id_valid,
    input logic id_illegal,

    // Decode-stage source addresses
    input logic [4:0] id_rs1_addr,
    input logic [4:0] id_rs2_addr,

    // Source resource requirements
    input logic id_rs1_required,
    input logic id_rs2_required,

    // Register file data
    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,

    // Execute-stage instruction status
    input logic ex_valid,
    input logic ex_illegal,

    // Execute-stage writeback information
    input logic        ex_reg_write,
    input logic [4:0]  ex_rd_addr,
    input logic        ex_result_ready,
    input logic [31:0] ex_wb_data,

    // Forwarding control outputs
    output logic forward_rs1,
    output logic forward_rs2,

    // Dependency information
    output logic rs1_dependency,
    output logic rs2_dependency,
    output logic dependency_stall,

    // Resolved operand values
    output logic [31:0] rs1_forwarded_data,
    output logic [31:0] rs2_forwarded_data

);

    logic producer_valid;
    logic consumer_valid;

    // A valid producer must intend to write
    // a nonzero architectural register.
    assign producer_valid =
        ex_valid       &&
        !ex_illegal    &&
        ex_reg_write   &&
        (ex_rd_addr != 5'd0);

    // A valid consumer must be legal.
    assign consumer_valid =
        id_valid && !id_illegal;

    // Detect RS1 RAW dependency
    assign rs1_dependency =
        consumer_valid   &&
        producer_valid   &&
        id_rs1_required  &&
        (id_rs1_addr != 5'd0) &&
        (id_rs1_addr == ex_rd_addr);

    // Detect RS2 RAW dependency
    assign rs2_dependency =
        consumer_valid   &&
        producer_valid   &&
        id_rs2_required  &&
        (id_rs2_addr != 5'd0) &&
        (id_rs2_addr == ex_rd_addr);

    // Forward only when the final result
    // is available.
    assign forward_rs1 =
        rs1_dependency && ex_result_ready;

    assign forward_rs2 =
        rs2_dependency && ex_result_ready;

    // Stall when a required dependency
    // cannot yet be resolved.
    assign dependency_stall =
        (rs1_dependency || rs2_dependency) &&
        !ex_result_ready;

    // First operand selection
    always_comb begin

        if (id_rs1_addr == 5'd0)
            rs1_forwarded_data = 32'd0;

        else if (forward_rs1)
            rs1_forwarded_data = ex_wb_data;

        else
            rs1_forwarded_data = id_rs1_data;

    end

    // Second operand selection
    always_comb begin

        if (id_rs2_addr == 5'd0)
            rs2_forwarded_data = 32'd0;

        else if (forward_rs2)
            rs2_forwarded_data = ex_wb_data;

        else
            rs2_forwarded_data = id_rs2_data;

    end

endmodule

