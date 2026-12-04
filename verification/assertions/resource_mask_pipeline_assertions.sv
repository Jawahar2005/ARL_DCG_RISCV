
module resource_mask_pipeline_assertions (

    input logic clk,
    input logic rst_n,

    input logic stall,
    input logic flush,

    input logic id_valid,
    input logic id_illegal,

    input logic [8:0] id_resource_mask,
    input logic [8:0] ex_resource_mask

);

    // A01: Flush clears resource mask

    a_mask_flush:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        flush |=> ex_resource_mask == 9'b0

    ) else $error("Resource mask flush failed");

    // A02: Stall retains resource mask

    a_mask_stall:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (stall && !flush)

        |=> $stable(ex_resource_mask)

    ) else $error("Resource mask stall failed");

    // A03: Invalid instruction clears mask

    a_mask_invalid:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (!stall && !flush && !id_valid)

        |=> ex_resource_mask == 9'b0

    ) else $error("Invalid resource mask failed");

    // A04: Illegal instruction clears mask

    a_mask_illegal:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (!stall && !flush &&
         id_valid && id_illegal)

        |=> ex_resource_mask == 9'b0

    ) else $error("Illegal resource mask failed");

    // A05: Legal instruction captures mask

    a_mask_capture:

    assert property (

        @(posedge clk)
        disable iff (!rst_n)

        (!stall && !flush &&
         id_valid && !id_illegal)

        |=> ex_resource_mask ==
            $past(id_resource_mask)

    ) else $error("Resource mask capture failed");

    // Functional coverage

    c_mask_capture:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        !stall && !flush &&
        id_valid && !id_illegal &&
        (|id_resource_mask)

    );

    c_mask_stall:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        stall && !flush &&
        (|ex_resource_mask)

    );

    c_mask_flush:

    cover property (

        @(posedge clk)
        disable iff (!rst_n)

        flush && (|ex_resource_mask)

    );

endmodule

bind id_ex_partitioned
    resource_mask_pipeline_assertions
    u_resource_mask_assertions (.*);

