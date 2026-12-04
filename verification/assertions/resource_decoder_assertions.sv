
module resource_decoder_assertions (

    input logic [31:0] instruction,

    input logic id_valid,
    input logic id_illegal,

    input logic rs1_required,
    input logic rs2_required,
    input logic imm_required,
    input logic pc_required,
    input logic rd_required,

    input logic alu_required,
    input logic branch_required,
    input logic mem_required,
    input logic store_data_required,

    input logic [8:0] resource_mask

);

    always_comb begin

        // A01: Invalid instruction suppression

        a_invalid:

        assert final (
            id_valid ||
            resource_mask == 9'd0
        )
        else $error(
            "Invalid instruction requests resources"
        );

        // A02: Illegal instruction suppression

        a_illegal:

        assert final (
            !id_illegal ||
            resource_mask == 9'd0
        )
        else $error(
            "Illegal instruction requests resources"
        );

        // A03: NOP resource suppression

        a_nop:

        assert final (
            instruction != 32'h00000013 ||
            resource_mask == 9'd0
        )
        else $error(
            "NOP requests execution resources"
        );

        // A04: Store requires memory

        a_store_memory:

        assert final (
            !store_data_required ||
            mem_required
        )
        else $error(
            "Store data requested without memory"
        );

        // A05: Store requires RS2

        a_store_rs2:

        assert final (
            !store_data_required ||
            rs2_required
        )
        else $error(
            "Store data requested without RS2"
        );

        // A06: Memory address calculation

        a_memory_alu:

        assert final (
            !mem_required ||
            (alu_required &&
             rs1_required &&
             imm_required)
        )
        else $error(
            "Memory address resources missing"
        );

        // A07: Destination x0 suppression

        a_x0_destination:

        assert final (
            instruction[11:7] != 5'd0 ||
            !rd_required
        )
        else $error(
            "Destination x0 incorrectly enabled"
        );

        // A08: Branch and memory exclusivity

        a_resource_exclusive:

        assert final (
            !(branch_required && mem_required)
        )
        else $error(
            "Conflicting execution resources"
        );

        // A09: Packed mask consistency

        a_mask_consistency:

        assert final (

            resource_mask == {

                rs1_required,
                rs2_required,
                imm_required,
                pc_required,
                rd_required,
                alu_required,
                branch_required,
                mem_required,
                store_data_required

            }

        )
        else $error(
            "Resource mask packing mismatch"
        );

    end

endmodule

bind resource_decoder
    resource_decoder_assertions
    u_resource_decoder_assertions (.*);

