module adaptive_pmu_assertions (


input logic clk,
input logic rst_n,

input logic [2:0] power_mode,

input logic id_valid,
input logic id_illegal,
input logic stall,
input logic flush,

input logic capture_allowed,

input logic [3:0] bank_enable_mask,
input logic [3:0] resource_bank_mask,
input logic [3:0] changed_bank_mask,
input logic [3:0] mandatory_bank_mask,

input logic operand_isolation_en,
input logic mode_error

);

default clocking cb @(posedge clk);
endclocking

default disable iff (!rst_n);

// A01: Pipeline safety

a_capture_safety:

assert property (

(!id_valid || id_illegal || stall || flush)

|-> bank_enable_mask == 4'b0000

) else $error("Unsafe bank enable");

// A02: D0/D1 conventional capture

a_conventional:

assert property (

capture_allowed &&
(power_mode inside {3'd0,3'd1})

|-> bank_enable_mask == 4'b1111

) else $error("Conventional mode failed");

// A03: Resource-aware mode

a_resource:

assert property (

capture_allowed && power_mode == 3'd2

|-> bank_enable_mask ==

(resource_bank_mask |
mandatory_bank_mask)

) else $error("Resource mode failed");

// A04: Adaptive mode

a_adaptive:

assert property (

capture_allowed &&
(power_mode inside {3'd3,3'd4})

|-> bank_enable_mask ==

((resource_bank_mask &
changed_bank_mask) |

mandatory_bank_mask)

) else $error("Adaptive mode failed");

// A05: Mandatory update preservation

a_mandatory:

assert property (

capture_allowed

|-> (bank_enable_mask &
mandatory_bank_mask)

== mandatory_bank_mask

) else $error("Mandatory update suppressed");

// A06: No unnecessary adaptive update

a_no_unnecessary:

assert property (

capture_allowed &&
(power_mode inside {3'd3,3'd4})

|-> (bank_enable_mask &

~(resource_bank_mask |
mandatory_bank_mask)) == 4'b0000

) else $error("Unnecessary bank enabled");

// A07: Operand isolation selection

a_isolation_mode:

assert property (

operand_isolation_en ==

(power_mode == 3'd4)

) else $error("Isolation mode mismatch");

// A08: Reserved mode fallback

a_reserved:

assert property (

capture_allowed && power_mode > 3'd4

|-> mode_error &&
bank_enable_mask == 4'b1111

) else $error("Reserved mode fallback failed");

// A09: Known functional enables

a_known_enables:

assert property (

!$isunknown(bank_enable_mask)

) else $error("Unknown bank enable detected");

// A10: Redundant update suppression

a_redundant:

assert property (

capture_allowed &&
(power_mode inside {3'd3,3'd4}) &&

changed_bank_mask == 4'b0000 &&
mandatory_bank_mask == 4'b0000

|-> bank_enable_mask == 4'b0000

) else $error("Redundant update not suppressed");

// =====================================
// COVERAGE PROPERTIES
// =====================================

c_d0: cover property (power_mode == 0);
c_d1: cover property (power_mode == 1);
c_d2: cover property (power_mode == 2);
c_d3: cover property (power_mode == 3);
c_d4: cover property (power_mode == 4);

c_all_suppressed:

cover property (

capture_allowed &&
bank_enable_mask == 4'b0000

);

c_all_enabled:

cover property (

capture_allowed &&
bank_enable_mask == 4'b1111

);

c_mandatory:

cover property (

capture_allowed &&
mandatory_bank_mask != 0 &&
changed_bank_mask == 0

);

endmodule

bind adaptive_pmu
adaptive_pmu_assertions
u_apmu_assertions (.*);
