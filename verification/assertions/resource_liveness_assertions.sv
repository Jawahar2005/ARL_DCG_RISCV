module resource_liveness_assertions (


input logic rst_n,

input logic id_valid,
input logic id_illegal,
input logic id_advance,

input logic id_ex_stall,
input logic id_ex_flush,

input logic [8:0] id_resource_mask,

input logic ex_valid,
input logic ex_illegal,
input logic ex_done,

input logic [8:0] ex_resource_mask,
input logic [8:0] pending_resource_mask,
input logic [8:0] mandatory_update_mask,

input logic id_update_allowed,

input logic [8:0] id_update_mask,
input logic [8:0] ex_active_mask,

input logic ex_busy,

input logic [8:0] mandatory_mask,
input logic [8:0] resource_live_mask

);

always_comb begin

// A01: Reset suppression

a_reset:

assert final (

rst_n ||

(!id_update_allowed &&
id_update_mask == 9'd0 &&
ex_active_mask == 9'd0 &&
mandatory_mask == 9'd0 &&
resource_live_mask == 9'd0 &&
!ex_busy)

) else $error("Reset suppression failed");

// A02: Stall blocks ID updates

a_stall:

assert final (

!id_ex_stall ||

(!id_update_allowed &&
id_update_mask == 9'd0)

) else $error("ID update during stall");

// A03: Flush blocks ID updates

a_flush:

assert final (

!id_ex_flush ||

(!id_update_allowed &&
id_update_mask == 9'd0)

) else $error("ID update during flush");

// A04: Invalid instruction suppression

a_invalid:

assert final (

id_valid ||
id_update_mask == 9'd0

) else $error("Invalid ID update");

// A05: Illegal instruction suppression

a_illegal:

assert final (

!id_illegal ||
id_update_mask == 9'd0

) else $error("Illegal ID update");

// A06: No unauthorized advancement

a_advance:

assert final (

id_advance ||
id_update_mask == 9'd0

) else $error("Unauthorized ID update");

// A07: No extra ID resources

a_id_subset:

assert final (

(id_update_mask &
~id_resource_mask) == 9'd0

) else $error("Unexpected ID resource");

// A08: Authorized resource propagation

a_id_propagation:

assert final (

!id_update_allowed ||

id_update_mask == id_resource_mask

) else $error("Missing ID resource");

// A09: Preserve valid EX resources

a_ex_preservation:

assert final (

!rst_n ||
!ex_valid ||
ex_illegal ||

((ex_active_mask & ex_resource_mask)
== ex_resource_mask)

) else $error("Required EX resource lost");

// A10: Preserve pending resources

a_pending:

assert final (

!rst_n ||

((ex_active_mask & pending_resource_mask)
== pending_resource_mask)

) else $error("Pending resource lost");

// A11: Busy execution detection

a_busy:

assert final (

!rst_n ||
!ex_valid ||
ex_done ||
ex_busy

) else $error("Busy EX not detected");

// A12: Mandatory update propagation

a_mandatory:

assert final (

!rst_n ||

mandatory_mask == mandatory_update_mask

) else $error("Mandatory update lost");

// A13: Combined mask consistency

a_combined:

assert final (

resource_live_mask ==

(id_update_mask |
ex_active_mask |
mandatory_mask)

) else $error("Combined mask mismatch");

end

endmodule

bind resource_liveness_controller
resource_liveness_assertions
u_resource_liveness_assertions (.*);
