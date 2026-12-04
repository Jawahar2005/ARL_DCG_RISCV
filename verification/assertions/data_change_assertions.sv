module data_change_assertions (


input logic [31:0] id_rs1_data,
input logic [31:0] id_rs2_data,
input logic [31:0] id_imm,
input logic [31:0] id_pc,
input logic [4:0]  id_rd_addr,

input logic [31:0] ex_rs1_data,
input logic [31:0] ex_rs2_data,
input logic [31:0] ex_imm,
input logic [31:0] ex_pc,
input logic [4:0]  ex_rd_addr,

input logic rs1_changed,
input logic rs2_changed,
input logic imm_changed,
input logic pc_changed,
input logic rd_changed,

input logic store_data_changed,

input logic [8:0] data_change_mask

);

always_comb begin

// A01: RS1 comparison correctness

a_rs1:

assert final (

rs1_changed ==
(id_rs1_data != ex_rs1_data)

) else $error("RS1 comparison failed");

// A02: RS2 comparison correctness

a_rs2:

assert final (

rs2_changed ==
(id_rs2_data != ex_rs2_data)

) else $error("RS2 comparison failed");

// A03: Immediate comparison

a_imm:

assert final (

imm_changed ==
(id_imm != ex_imm)

) else $error("IMM comparison failed");

// A04: PC comparison

a_pc:

assert final (

pc_changed ==
(id_pc != ex_pc)

) else $error("PC comparison failed");

// A05: RD comparison

a_rd:

assert final (

rd_changed ==
(id_rd_addr != ex_rd_addr)

) else $error("RD comparison failed");

// A06: Shared store data comparison

a_store:

assert final (

store_data_changed == rs2_changed

) else $error("Store comparison failed");

// A07: Execution resource bypass

a_bypass:

assert final (

data_change_mask[3:1] == 3'b111

) else $error("Execution bypass failed");

// A08: Packed mask consistency

a_mask:

assert final (

data_change_mask == {

rs1_changed,
rs2_changed,
imm_changed,
pc_changed,
rd_changed,

3'b111,

store_data_changed

}

) else $error("Data change mask mismatch");

// A09: Identical payload suppression

a_equal:

assert final (

!((id_rs1_data == ex_rs1_data) &&
(id_rs2_data == ex_rs2_data) &&
(id_imm      == ex_imm) &&
(id_pc       == ex_pc) &&
(id_rd_addr  == ex_rd_addr))

||

data_change_mask == 9'b000001110

) else $error("Redundant update detected");

end

endmodule

bind data_change_detector
data_change_assertions
u_data_change_assertions (.*);
