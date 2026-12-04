
module hazard_unit (

    // Decode-stage status
    input logic id_valid,

    // Execute-stage status
    input logic ex_valid,
    input logic ex_ready,

    // Forwarding-unit dependency status
    input logic dependency_stall,

    // Branch-unit redirect request
    input logic ex_redirect_valid,

    // Execution-stage fault
    input logic ex_fault,

    // Instruction fetch availability
    input logic fetch_ready,

    // Processor halt request
    input logic halt_req,

    // Program Counter control
    output logic pc_stall,

    // IF/ID register control
    output logic if_id_stall,
    output logic if_id_flush,

    // ID/EX register control
    output logic id_ex_stall,
    output logic id_ex_flush,

    // Accepted control-flow redirect
    output logic redirect_accept,

    // Architectural completion
    output logic ex_commit,

    // Pipeline advancement
    output logic id_advance,
    output logic fetch_accept,

    // Fault handling
    output logic fault_accept,

    // Overall pipeline stall indication
    output logic pipeline_stall

);

    always_comb begin

        // =============================
        // Default output assignments
        // =============================

        pc_stall        = 1'b0;

        if_id_stall     = 1'b0;
        if_id_flush     = 1'b0;

        id_ex_stall     = 1'b0;
        id_ex_flush     = 1'b0;

        redirect_accept = 1'b0;

        ex_commit       = 1'b0;

        id_advance      = 1'b0;
        fetch_accept    = 1'b0;

        fault_accept    = 1'b0;
        pipeline_stall  = 1'b0;

        // =============================
        // Priority 1: Processor halt
        // =============================

        if (halt_req) begin

            pc_stall       = 1'b1;
            if_id_stall    = 1'b1;
            id_ex_stall    = 1'b1;

            pipeline_stall = 1'b1;

        end

        // =============================
        // Priority 2: Execute fault
        // =============================

        else if (ex_valid && ex_fault) begin

            pc_stall       = 1'b1;

            if_id_flush    = 1'b1;
            id_ex_flush    = 1'b1;

            fault_accept   = 1'b1;

            pipeline_stall = 1'b1;

        end

        // =============================
        // Priority 3: Execute backpressure
        // =============================

        else if (ex_valid && !ex_ready) begin

            pc_stall       = 1'b1;

            if_id_stall    = 1'b1;
            id_ex_stall    = 1'b1;

            pipeline_stall = 1'b1;

        end

        // =============================
        // Priority 4: Branch or jump
        // =============================

        else if (ex_valid && ex_redirect_valid) begin

            redirect_accept = 1'b1;

            if_id_flush     = 1'b1;
            id_ex_flush     = 1'b1;

            // Older branch/jump completes.
            ex_commit       = 1'b1;

        end

        // =============================
        // Priority 5: Unresolved RAW
        // =============================

        else if (id_valid && dependency_stall) begin

            pc_stall       = 1'b1;

            if_id_stall    = 1'b1;

            // Execute slot can be released.
            // Insert a bubble instead of
            // capturing unresolved operands.
            id_ex_flush    = 1'b1;

            ex_commit      = ex_valid;

            pipeline_stall = 1'b1;

        end

        // =============================
        // Priority 6: Fetch unavailable
        // =============================

        else if (!fetch_ready) begin

            pc_stall       = 1'b1;

            // Consume the current decode
            // instruction without replacing it.
            if_id_flush    = 1'b1;

            id_advance     = id_valid;

            ex_commit      = ex_valid;

            pipeline_stall = 1'b1;

        end

        // =============================
        // Priority 7: Normal operation
        // =============================

        else begin

            fetch_accept = 1'b1;

            id_advance   = id_valid;

            ex_commit    = ex_valid;

        end

    end

endmodule

