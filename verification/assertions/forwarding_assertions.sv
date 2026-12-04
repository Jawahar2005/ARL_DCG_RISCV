
module forwarding_assertions (

    input logic clk,
    input logic rst_n,

    input logic id_valid,
    input logic id_illegal,

    input logic [4:0] id_rs1_addr,
    input logic [4:0] id_rs2_addr,

    input logic id_rs1_required,
    input logic id_rs2_required,

    input logic [31:0] id_rs1_data,
    input logic [31:0] id_rs2_data,

    input logic ex_valid,
    input logic ex_illegal,
    input logic ex_reg_write,

    input logic [4:0] ex_rd_addr,

    input logic ex_result_ready,
    input logic [31:0] ex_wb_data,

    input logic forward_rs1,
    input logic forward_rs2,

    input logic rs1_dependency,
    input logic rs2_dependency,
    input logic dependency_stall,

    input logic [31:0] rs1_forwarded_data,
    input logic [31:0] rs2_forwarded_data

);

    // Assertion 1: RS1 forwarding correctness
    a_rs1_forwarding:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            forward_rs1 |-> (

                id_valid &&
                !id_illegal &&
                id_rs1_required &&

                ex_valid &&
                !ex_illegal &&
                ex_reg_write &&
                ex_result_ready &&

                ex_rd_addr != 0 &&
                id_rs1_addr == ex_rd_addr &&

                rs1_forwarded_data == ex_wb_data

            )
        )
        else $error("SVA: Incorrect RS1 forwarding");

    // Assertion 2: RS2 forwarding correctness
    a_rs2_forwarding:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            forward_rs2 |-> (

                id_valid &&
                !id_illegal &&
                id_rs2_required &&

                ex_valid &&
                !ex_illegal &&
                ex_reg_write &&
                ex_result_ready &&

                ex_rd_addr != 0 &&
                id_rs2_addr == ex_rd_addr &&

                rs2_forwarded_data == ex_wb_data

            )
        )
        else $error("SVA: Incorrect RS2 forwarding");

    // Assertion 3: x0 protection
    a_x0_protection:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (ex_rd_addr == 0)

            |-> (!forward_rs1 && !forward_rs2)
        )
        else $error("SVA: Forwarding from x0");

    // Assertion 4: Unused RS1
    a_unused_rs1:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !id_rs1_required

            |-> (!forward_rs1 && !rs1_dependency)
        )
        else $error("SVA: Unused RS1 dependency");

    // Assertion 5: Unused RS2
    a_unused_rs2:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            !id_rs2_required

            |-> (!forward_rs2 && !rs2_dependency)
        )
        else $error("SVA: Unused RS2 dependency");

    // Assertion 6: Unavailable result
    a_dependency_stall:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            ((rs1_dependency || rs2_dependency) &&
             !ex_result_ready)

            |-> (
                dependency_stall &&
                !forward_rs1 &&
                !forward_rs2
            )
        )
        else $error("SVA: Missing dependency stall");

    // Assertion 7: Ready dependency must forward
    a_ready_rs1:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (rs1_dependency && ex_result_ready)

            |-> forward_rs1
        )
        else $error("SVA: Missing RS1 forwarding");

    // Assertion 8: Ready dependency must forward
    a_ready_rs2:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (rs2_dependency && ex_result_ready)

            |-> forward_rs2
        )
        else $error("SVA: Missing RS2 forwarding");

    // Assertion 9: RS1 register-file fallback
    a_rs1_fallback:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!forward_rs1 && id_rs1_addr != 0)

            |-> (rs1_forwarded_data == id_rs1_data)
        )
        else $error("SVA: RS1 fallback failed");

    // Assertion 10: RS2 register-file fallback
    a_rs2_fallback:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (!forward_rs2 && id_rs2_addr != 0)

            |-> (rs2_forwarded_data == id_rs2_data)
        )
        else $error("SVA: RS2 fallback failed");

    // Assertion 11: RS1 x0 value
    a_rs1_zero:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (id_rs1_addr == 0)

            |-> (rs1_forwarded_data == 0)
        )
        else $error("SVA: Incorrect RS1 x0 value");

    // Assertion 12: RS2 x0 value
    a_rs2_zero:

        assert property (
            @(posedge clk)
            disable iff (!rst_n)

            (id_rs2_addr == 0)

            |-> (rs2_forwarded_data == 0)
        )
        else $error("SVA: Incorrect RS2 x0 value");

    // Functional protocol coverage
    c_rs1_only:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            forward_rs1 && !forward_rs2
        );

    c_rs2_only:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            !forward_rs1 && forward_rs2
        );

    c_dual_forward:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            forward_rs1 && forward_rs2
        );

    c_dependency_stall:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)
            dependency_stall
        );

    c_dependency_recovery:

        cover property (
            @(posedge clk)
            disable iff (!rst_n)

            dependency_stall
            ##1 (forward_rs1 || forward_rs2)
        );

endmodule

