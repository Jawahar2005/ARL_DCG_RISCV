
module branch_unit (

    input  logic        ex_valid,

    input  logic        branch,
    input  logic        jump,
    input  logic        jalr,

    input  logic [2:0]  funct3,

    input  logic [31:0] pc,
    input  logic [31:0] rs1_data,
    input  logic [31:0] rs2_data,
    input  logic [31:0] imm_out,

    output logic        branch_taken,

    output logic        redirect_valid,
    output logic [31:0] redirect_pc,

    output logic        target_misaligned,
    output logic        illegal

);

    logic [31:0] target_addr;

    always_comb begin

        // Default assignments
        branch_taken      = 1'b0;
        redirect_valid    = 1'b0;
        redirect_pc       = 32'd0;

        target_misaligned = 1'b0;
        illegal           = 1'b0;

        target_addr       = 32'd0;

        // Process only valid instructions
        if (ex_valid) begin

            // Conflicting control signals
            if ((branch && jump) ||
                (jalr && !jump)) begin

                illegal = 1'b1;

            end

            // Unconditional jump
            else if (jump) begin

                // JALR
                if (jalr) begin

                    if (funct3 == 3'b000) begin

                        branch_taken = 1'b1;

                        target_addr =
                            (rs1_data + imm_out) &
                            32'hFFFFFFFE;

                    end
                    else begin

                        illegal = 1'b1;

                    end

                end

                // JAL
                else begin

                    branch_taken = 1'b1;

                    target_addr = pc + imm_out;

                end

            end

            // Conditional branch
            else if (branch) begin

                target_addr = pc + imm_out;

                case (funct3)

                    // BEQ
                    3'b000: begin

                        branch_taken =
                            (rs1_data == rs2_data);

                    end

                    // BNE
                    3'b001: begin

                        branch_taken =
                            (rs1_data != rs2_data);

                    end

                    // BLT
                    3'b100: begin

                        branch_taken =
                            ($signed(rs1_data) <
                             $signed(rs2_data));

                    end

                    // BGE
                    3'b101: begin

                        branch_taken =
                            ($signed(rs1_data) >=
                             $signed(rs2_data));

                    end

                    // BLTU
                    3'b110: begin

                        branch_taken =
                            (rs1_data < rs2_data);

                    end

                    // BGEU
                    3'b111: begin

                        branch_taken =
                            (rs1_data >= rs2_data);

                    end

                    default: begin

                        illegal = 1'b1;

                    end

                endcase

            end

            // Validate taken branch or jump target
            if (branch_taken && !illegal) begin

                // RV32I requires 4-byte alignment
                if (target_addr[1:0] != 2'b00) begin

                    target_misaligned = 1'b1;

                end
                else begin

                    redirect_valid = 1'b1;
                    redirect_pc    = target_addr;

                end

            end

        end

    end

endmodule

