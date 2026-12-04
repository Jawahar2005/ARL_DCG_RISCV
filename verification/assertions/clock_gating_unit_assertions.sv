module clock_gating_unit_assertions (


input logic clk,
input logic rst_n,

input logic rs1_clk,
input logic rs2_clk,
input logic imm_clk,
input logic rd_clk,

input logic [63:0] source_edges,

input logic [63:0] rs1_edges,
input logic [63:0] rs2_edges,
input logic [63:0] imm_edges,
input logic [63:0] rd_edges,

input logic [63:0] possible_bank_edges,
input logic [63:0] actual_bank_edges,
input logic [63:0] suppressed_bank_edges,

input logic [63:0] possible_bit_edges,
input logic [63:0] actual_bit_edges,
input logic [63:0] suppressed_bit_edges

);

// A01: No gated clock may remain high
// while the source clock is low.
// Deferred assertion avoids delta-cycle races.

always @(clk or rs1_clk or rs2_clk or
imm_clk or rd_clk or rst_n) begin

a_low_phase:

assert final (

!rst_n || clk ||

({rs1_clk,rs2_clk,imm_clk,rd_clk}
=== 4'b0000)

) else $error("Gated clock high in low phase");

end

// Sample counters after the rising-edge updates.

// A02: RS1 edge bound

a_rs1_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

rs1_edges <= source_edges

);

// A03: RS2 edge bound

a_rs2_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

rs2_edges <= source_edges

);

// A04: Immediate edge bound

a_imm_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

imm_edges <= source_edges

);

// A05: Destination edge bound

a_rd_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

rd_edges <= source_edges

);

// A06: Aggregate bank-edge bound

a_bank_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

actual_bank_edges <= possible_bank_edges

);

// A07: Aggregate bit-edge bound

a_bit_bound:

assert property (

@(negedge clk) disable iff (!rst_n)

actual_bit_edges <= possible_bit_edges

);

// A08: Bank accounting

a_bank_accounting:

assert property (

@(negedge clk) disable iff (!rst_n)

possible_bank_edges ==

actual_bank_edges + suppressed_bank_edges

);

// A09: Weighted bit accounting

a_bit_accounting:

assert property (

@(negedge clk) disable iff (!rst_n)

possible_bit_edges ==

actual_bit_edges + suppressed_bit_edges

);

// Coverage properties

c_rs1_active:

cover property (

@(negedge clk) disable iff (!rst_n)

rs1_edges > 0

);

c_rs2_active:

cover property (

@(negedge clk) disable iff (!rst_n)

rs2_edges > 0

);

c_imm_active:

cover property (

@(negedge clk) disable iff (!rst_n)

imm_edges > 0

);

c_rd_active:

cover property (

@(negedge clk) disable iff (!rst_n)

rd_edges > 0

);

c_suppression:

cover property (

@(negedge clk) disable iff (!rst_n)

suppressed_bank_edges > 0

);

endmodule

bind clock_gating_unit
clock_gating_unit_assertions
u_cgu_assertions (.*);
