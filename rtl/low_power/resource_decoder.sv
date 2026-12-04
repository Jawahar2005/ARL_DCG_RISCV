
module resource_decoder (

    input  logic [31:0] instruction,
    input  logic        id_valid,
    input  logic        id_illegal,

    output logic rs1_required,
    output logic rs2_required,
    output logic imm_required,
    output logic pc_required,
    output logic rd_required,

    output logic alu_required,
    output logic branch_required,
    output logic mem_required,
    output logic store_data_required,

    output logic [8:0] resource_mask

);

    // RV32I opcode definitions

    localparam logic [6:0] OP_R      = 7'h33;
    localparam logic [6:0] OP_I      = 7'h13;
    localparam logic [6:0] OP_LOAD   = 7'h03;
    localparam logic [6:0] OP_STORE  = 7'h23;
    localparam logic [6:0] OP_BRANCH = 7'h63;
    localparam logic [6:0] OP_LUI    = 7'h37;
    localparam logic [6:0] OP_AUIPC  = 7'h17;
    localparam logic [6:0] OP_JAL    = 7'h6F;
    localparam logic [6:0] OP_JALR   = 7'h67;

    localparam logic [31:0] NOP =
        32'h00000013;

    logic [6:0] opcode;
    logic [4:0] rd_addr;

    assign opcode  = instruction[6:0];
    assign rd_addr = instruction[11:7];

    // =====================================
    // RESOURCE USAGE DECODING
    // =====================================

    always_comb begin

        // Default: no resource required

        rs1_required        = 1'b0;
        rs2_required        = 1'b0;
        imm_required        = 1'b0;
        pc_required         = 1'b0;
        rd_required         = 1'b0;

        alu_required        = 1'b0;
        branch_required     = 1'b0;
        mem_required        = 1'b0;
        store_data_required = 1'b0;

        // Decode only valid, legal,
        // non-NOP instructions.

        if (id_valid && !id_illegal &&
            instruction != NOP) begin

            case (opcode)

                // R-type arithmetic

                OP_R: begin

                    rs1_required = 1'b1;
                    rs2_required = 1'b1;
                    rd_required  = (rd_addr != 5'd0);
                    alu_required = 1'b1;

                end

                // I-type arithmetic

                OP_I: begin

                    rs1_required = 1'b1;
                    imm_required = 1'b1;
                    rd_required  = (rd_addr != 5'd0);
                    alu_required = 1'b1;

                end

                // Load instructions

                OP_LOAD: begin

                    rs1_required = 1'b1;
                    imm_required = 1'b1;
                    rd_required  = (rd_addr != 5'd0);

                    alu_required = 1'b1;
                    mem_required = 1'b1;

                end

                // Store instructions

                OP_STORE: begin

                    rs1_required        = 1'b1;
                    rs2_required        = 1'b1;
                    imm_required        = 1'b1;

                    alu_required        = 1'b1;
                    mem_required        = 1'b1;
                    store_data_required = 1'b1;

                end

                // Conditional branch instructions

                OP_BRANCH: begin

                    rs1_required    = 1'b1;
                    rs2_required    = 1'b1;
                    imm_required    = 1'b1;
                    pc_required     = 1'b1;
                    branch_required = 1'b1;

                end

                // Load upper immediate

                OP_LUI: begin

                    imm_required = 1'b1;
                    rd_required  = (rd_addr != 5'd0);

                end

                // Add upper immediate to PC

                OP_AUIPC: begin

                    imm_required = 1'b1;
                    pc_required  = 1'b1;
                    rd_required  = (rd_addr != 5'd0);
                    alu_required = 1'b1;

                end

                // Jump and link

                OP_JAL: begin

                    imm_required    = 1'b1;
                    pc_required     = 1'b1;
                    rd_required     = (rd_addr != 5'd0);
                    branch_required = 1'b1;

                end

                // Jump and link register

                OP_JALR: begin

                    rs1_required    = 1'b1;
                    imm_required    = 1'b1;
                    rd_required     = (rd_addr != 5'd0);
                    pc_required     = (rd_addr != 5'd0);
                    branch_required = 1'b1;

                end

                default: begin

                    // Unsupported opcode:
                    // retain zero resource usage.

                end

            endcase

        end

    end

    // =====================================
    // PACKED RESOURCE MASK
    // =====================================

    assign resource_mask = {

        rs1_required,
        rs2_required,
        imm_required,
        pc_required,
        rd_required,
        alu_required,
        branch_required,
        mem_required,
        store_data_required

    };

endmodule

