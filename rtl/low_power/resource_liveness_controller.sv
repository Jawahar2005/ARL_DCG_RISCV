
module resource_liveness_controller (

    input  logic rst_n,

    // ID-stage information
    input  logic id_valid,
    input  logic id_illegal,
    input  logic id_advance,

    input  logic id_ex_stall,
    input  logic id_ex_flush,

    input  logic [8:0] id_resource_mask,

    // EX-stage information
    input  logic ex_valid,
    input  logic ex_illegal,
    input  logic ex_done,

    input  logic [8:0] ex_resource_mask,

    // Outstanding operation requirements
    input  logic [8:0] pending_resource_mask,

    // Mandatory sequential updates
    input  logic [8:0] mandatory_update_mask,

    // Resource liveness outputs
    output logic id_update_allowed,

    output logic [8:0] id_update_mask,
    output logic [8:0] ex_active_mask,

    output logic ex_busy,

    output logic [8:0] mandatory_mask,
    output logic [8:0] resource_live_mask

);

    // =====================================
    // 1. ID-STAGE UPDATE AUTHORIZATION
    // =====================================

    assign id_update_allowed =

        rst_n          &&
        id_valid       &&
        !id_illegal    &&
        id_advance     &&
        !id_ex_stall   &&
        !id_ex_flush;

    // =====================================
    // 2. ID RESOURCE UPDATE MASK
    // =====================================

    assign id_update_mask =

        id_update_allowed
        ? id_resource_mask
        : 9'b000000000;

    // =====================================
    // 3. EX-STAGE RESOURCE ACTIVITY
    // =====================================

    always_comb begin

        ex_active_mask = 9'b000000000;

        if (rst_n) begin

            // Preserve resources belonging
            // to the current EX instruction.

            if (ex_valid && !ex_illegal)

                ex_active_mask =
                    ex_resource_mask;

            // Preserve outstanding operations
            // independently of younger ID state.

            ex_active_mask =

                ex_active_mask |
                pending_resource_mask;

        end

    end

    // =====================================
    // 4. EXECUTION BUSY STATUS
    // =====================================

    assign ex_busy =

        rst_n && (

            (ex_valid && !ex_done) ||

            (|pending_resource_mask)

        );

    // =====================================
    // 5. MANDATORY RESOURCE UPDATES
    // =====================================

    assign mandatory_mask =

        rst_n
        ? mandatory_update_mask
        : 9'b000000000;

    // =====================================
    // 6. COMBINED RESOURCE ACTIVITY
    // =====================================

    // For monitoring and activity analysis.
    // Do not directly use as a clock enable.

    assign resource_live_mask =

        id_update_mask |
        ex_active_mask |
        mandatory_mask;

endmodule

