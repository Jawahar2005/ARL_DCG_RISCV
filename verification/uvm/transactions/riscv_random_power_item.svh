`ifndef RISCV_RANDOM_POWER_ITEM_SVH
`define RISCV_RANDOM_POWER_ITEM_SVH

typedef enum int {

    PWR_RUN,
    PWR_HALT,
    PWR_TEST_BYPASS

} riscv_random_power_op_e;


class riscv_random_power_item extends uvm_sequence_item;

    `uvm_object_utils(riscv_random_power_item)


    rand riscv_random_power_op_e operation;

    rand int unsigned duration_cycles;


    // =====================================
    // Operation distribution
    // =====================================

    constraint c_operation {

        operation dist {

            PWR_RUN         := 50,

            PWR_HALT        := 30,

            PWR_TEST_BYPASS := 20

        };

    }


    // =====================================
    // Duration constraints
    // =====================================

    constraint c_duration {

        solve operation before duration_cycles;


        if (operation == PWR_RUN)

            duration_cycles inside {[1:20]};


        if (operation == PWR_HALT)

            duration_cycles inside {[1:30]};


        if (operation == PWR_TEST_BYPASS)

            duration_cycles inside {[1:15]};

    }


    function new(
        string name = "riscv_random_power_item"
    );

        super.new(name);

    endfunction


    // =====================================
    // Validate transaction
    // =====================================

    function bit is_valid();

        case (operation)

            PWR_RUN:

                return duration_cycles >= 1 &&
                       duration_cycles <= 20;


            PWR_HALT:

                return duration_cycles >= 1 &&
                       duration_cycles <= 30;


            PWR_TEST_BYPASS:

                return duration_cycles >= 1 &&
                       duration_cycles <= 15;


            default:

                return 0;

        endcase

    endfunction


    // =====================================
    // Expected reset signal
    // =====================================

    function bit get_reset_n();

        return 1'b1;

    endfunction


    // =====================================
    // Expected halt signal
    // =====================================

    function bit get_halt_req();

        return operation != PWR_RUN;

    endfunction


    // =====================================
    // Expected test bypass signal
    // =====================================

    function bit get_test_en();

        return operation == PWR_TEST_BYPASS;

    endfunction


    // =====================================
    // Convert to existing driver transaction
    // =====================================

    function riscv_control_item to_control_item();

        riscv_control_item control;


        if (!is_valid())

            `uvm_fatal(
                "POWER_ITEM",
                "Invalid randomized power transaction"
            )


        control = riscv_control_item::
            type_id::create("control");


        case (operation)

            PWR_RUN:

                control.operation = CTRL_RUN;


            PWR_HALT:

                control.operation = CTRL_HALT;


            PWR_TEST_BYPASS:

                control.operation = CTRL_TEST_BYPASS;


            default:

                `uvm_fatal(
                    "POWER_ITEM",
                    "Unsupported power operation"
                )

        endcase


        control.duration_cycles = duration_cycles;


        return control;

    endfunction


    // =====================================
    // Copy support
    // =====================================

    virtual function void do_copy(
        uvm_object rhs
    );

        riscv_random_power_item source;


        super.do_copy(rhs);


        if (!$cast(source, rhs))

            `uvm_fatal(
                "POWER_COPY",
                "Invalid transaction copy"
            )


        operation = source.operation;

        duration_cycles = source.duration_cycles;

    endfunction


    // =====================================
    // Transaction reporting
    // =====================================

    virtual function string convert2string();

        return $sformatf(
            "operation=%s cycles=%0d rst_n=%0b halt_req=%0b test_en=%0b",
            operation.name(),
            duration_cycles,
            get_reset_n(),
            get_halt_req(),
            get_test_en()
        );

    endfunction

endclass

`endif
