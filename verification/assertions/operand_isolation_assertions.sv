
module operand_isolation_assertions (

    input logic isolation_en,
    input logic ex_valid,
    input logic ex_illegal,

    input logic [8:0] ex_resource_mask,

    input logic [31:0] alu_a_in,
    input logic [31:0] alu_b_in,
    input logic [3:0] alu_ctrl_in,

    input logic [31:0] branch_rs1_in,
    input logic [31:0] branch_rs2_in,
    input logic [31:0] branch_pc_in,
    input logic [31:0] branch_imm_in,
    input logic [2:0] branch_funct3_in,

    input logic [31:0] mem_addr_in,
    input logic [31:0] store_data_in,

    input logic [31:0] alu_a_out,
    input logic [31:0] alu_b_out,
    input logic [3:0] alu_ctrl_out,

    input logic [31:0] branch_rs1_out,
    input logic [31:0] branch_rs2_out,
    input logic [31:0] branch_pc_out,
    input logic [31:0] branch_imm_out,
    input logic [2:0] branch_funct3_out,

    input logic [31:0] mem_addr_out,
    input logic [31:0] store_data_out,

    input logic alu_active,
    input logic branch_active,
    input logic mem_active,
    input logic store_active,

    input logic [3:0] isolated_mask

);

    always_comb begin

        // Avoid evaluating assertions with
        // unknown startup control values.

        if (!$isunknown({

            isolation_en,
            ex_valid,
            ex_illegal,
            ex_resource_mask

        })) begin

            // A01: ALU isolation

            a_alu_isolation:

            assert final (

                !isolation_en ||
                alu_active ||

                ({alu_a_out,alu_b_out,
                  alu_ctrl_out} === 68'd0)

            ) else $error("ALU isolation failed");

            // A02: ALU transparency

            a_alu_transparency:

            assert final (

                (isolation_en && !alu_active) ||

                ({alu_a_out,alu_b_out,alu_ctrl_out}
                 ===
                 {alu_a_in,alu_b_in,alu_ctrl_in})

            ) else $error("ALU transparency failed");

            // A03: Branch isolation

            a_branch_isolation:

            assert final (

                !isolation_en ||
                branch_active ||

                ({branch_rs1_out,
                  branch_rs2_out,
                  branch_pc_out,
                  branch_imm_out,
                  branch_funct3_out} === 131'd0)

            ) else $error("Branch isolation failed");

            // A04: Branch transparency

            a_branch_transparency:

            assert final (

                (isolation_en && !branch_active) ||

                ({branch_rs1_out,
                  branch_rs2_out,
                  branch_pc_out,
                  branch_imm_out,
                  branch_funct3_out}
                 ===
                 {branch_rs1_in,
                  branch_rs2_in,
                  branch_pc_in,
                  branch_imm_in,
                  branch_funct3_in})

            ) else $error("Branch transparency failed");

            // A05: Memory address isolation

            a_mem_isolation:

            assert final (

                !isolation_en ||
                mem_active ||
                mem_addr_out === 32'd0

            ) else $error("Memory isolation failed");

            // A06: Memory transparency

            a_mem_transparency:

            assert final (

                (isolation_en && !mem_active) ||
                mem_addr_out === mem_addr_in

            ) else $error("Memory transparency failed");

            // A07: Store-data isolation

            a_store_isolation:

            assert final (

                !isolation_en ||
                store_active ||
                store_data_out === 32'd0

            ) else $error("Store isolation failed");

            // A08: Store-data transparency

            a_store_transparency:

            assert final (

                (isolation_en && !store_active) ||
                store_data_out === store_data_in

            ) else $error("Store transparency failed");

            // A09: Invalid/illegal resource safety

            a_invalid_resources:

            assert final (

                (ex_valid && !ex_illegal) ||

                ({alu_active,branch_active,
                  mem_active,store_active}
                 === 4'b0000)

            ) else $error("Invalid resource active");

            // A10: Store requires memory

            a_store_dependency:

            assert final (

                !store_active || mem_active

            ) else $error("Invalid store activity");

            // A11: Isolation status consistency

            a_isolation_status:

            assert final (

                isolated_mask ===

                (isolation_en ?

                    {!alu_active,
                     !branch_active,
                     !mem_active,
                     !store_active}

                    : 4'b0000)

            ) else $error("Isolation mask mismatch");

        end

    end

endmodule

bind operand_isolation_unit
    operand_isolation_assertions
    u_oiu_assertions (.*);

