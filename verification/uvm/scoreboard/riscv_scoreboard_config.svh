`ifndef RISCV_SCOREBOARD_CONFIG_SVH
`define RISCV_SCOREBOARD_CONFIG_SVH

class riscv_scoreboard_config extends uvm_object;

    `uvm_object_utils(riscv_scoreboard_config)

    string program_file =
        "../programs/hex/rv32i_full_test.hex";

    int unsigned expected_retirements = 253;

    logic [31:0] completion_pc = 32'h00000190;

    logic [4:0] completion_rd = 5'd31;

    logic [31:0] completion_value = 32'd1;

    logic [31:0] expected_final_pc = 32'h00000194;


    function new(
        string name = "riscv_scoreboard_config"
    );

        super.new(name);

    endfunction


    function bit is_valid();

        if (program_file == "")
            return 0;

        if (expected_retirements == 0)
            return 0;

        if ($isunknown({
            completion_pc,
            completion_rd,
            completion_value,
            expected_final_pc
        }))
            return 0;

        if (completion_pc[1:0] != 0)
            return 0;

        if (expected_final_pc[1:0] != 0)
            return 0;

        if (completion_rd == 0)
            return 0;

        return 1;

    endfunction


    virtual function string convert2string();

        return $sformatf(
            "Program=%s Retirements=%0d Completion_PC=%08h RD=%0d Value=%08h Final_PC=%08h",
            program_file,
            expected_retirements,
            completion_pc,
            completion_rd,
            completion_value,
            expected_final_pc
        );

    endfunction

endclass

`endif
