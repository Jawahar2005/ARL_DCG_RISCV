bind riscv_core_low_power
    low_power_assertions u_lp_assertions (


.clk(clk),
.rst_n(rst_n),

.rs1_en(u_id_ex.rs1_en),
.rs2_en(u_id_ex.rs2_en),
.imm_en(u_id_ex.imm_en),
.rd_en(u_id_ex.rd_en),

.ex_rs1_data(ex_rs1_data),
.ex_rs2_data(ex_rs2_data),
.ex_imm(ex_imm),
.ex_rd(ex_rd),

.ex_pc(ex_pc),
.ex_instruction(ex_instruction),

.ex_valid(ex_valid),
.ex_fault(ex_fault),
.ex_commit(ex_commit),

.id_ex_stall(id_ex_stall),
.id_ex_flush(id_ex_flush),

.halted(halted),

.retire_valid(retire_valid),
.retire_reg_write(retire_reg_write),
.retire_rd(retire_rd),

.retire_mem_read(retire_mem_read),
.retire_mem_write(retire_mem_write)

);
