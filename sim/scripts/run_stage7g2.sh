#!/bin/bash

set -eo pipefail

cd "$(dirname "$0")/.."

source uvm_setup.sh

START="${1:-2026}"
END="${2:-2035}"

R="../reports/uvm/results"
L="../reports/uvm/logs"
C="../reports/uvm/coverage"
W="../reports/uvm/waveforms"

mkdir -p "$R" "$L" "$C" "$W"

if [ ! -s scripts/validate_stage7g2.awk ]; then
    echo "ERROR: validate_stage7g2.awk is missing"
    exit 1
fi

SUMMARY="$R/uvm_stage7g2_regression.csv"

echo "Seed,Power_Seed,Power_Mode,Retirements,Field_Checks,Explicit_Checks,Protocol_Checks,Total_Checks,Passed,Failed,Halt_Suppression,Bypass_Delivery,Status" > "$SUMMARY"

metric() {
    awk -F, -v key="$2" '
    $1==key {
        gsub(/\r/,"",$2)
        print $2
    }' "$1"
}

COUNT=0

for SEED in $(seq "$START" "$END")
do

    PSEED=$((SEED+7000))

    HEX="../programs/hex/rv32i_random_${SEED}.hex"

    REF="$R/rv32i_random_${SEED}_reference.csv"

    test -s "$HEX"
    test -s "$REF"

    for MODE in 0 1 2 3 4
    do

        LIB="work_stage7g2"

        if [ "$MODE" -eq 0 ]; then
            LIB="work_stage7g2_d0"
        fi

        NAME="uvm_stage7g2_seed${SEED}_D${MODE}"

        DUT="$R/${NAME}.csv"
        LOG="$L/${NAME}.log"
        UCDB="$C/${NAME}.ucdb"
        WLF="$W/${NAME}.wlf"

        rm -f "$DUT" "$LOG" "$UCDB" "$WLF"

        echo "================================"
        echo "Program seed=$SEED"
        echo "Power seed=$PSEED"
        echo "Mode=D$MODE"
        echo "================================"

        vsim -c \
        -L "$LIB" \
        -L work_lp \
        -L mtiUvm \
        -coverage \
        -onfinish stop \
        -voptargs=+acc \
        -sv_seed "$SEED" \
        -gMODE="$MODE" \
        -gPROGRAM_FILE="$HEX" \
        "${LIB}.riscv_uvm_stage7g2_tb" \
        +PROGRAM_SEED="$SEED" \
        +POWER_SEED="$PSEED" \
        +POWER_OPERATIONS=100 \
        +UVM_VERBOSITY=UVM_MEDIUM \
        +UVM_NO_RELNOTES \
        -l "$LOG" \
        -wlf "$WLF" \
        -do "log -r /*; run -all; coverage save $UCDB; quit -f"

        test -s "$DUT"
        test -s "$UCDB"

        awk -F, \
        -v seed="$SEED" \
        -v pseed="$PSEED" \
        -v mode="$MODE" \
        -f scripts/validate_stage7g2.awk \
        "$REF" "$DUT"

        grep -q \
        "UVM STAGE 7G.2 VERIFICATION PASSED" \
        "$LOG"

        grep -Eq \
        'UVM_ERROR[[:space:]]*:[[:space:]]*0[[:space:]]*$' \
        "$LOG"

        grep -Eq \
        'UVM_FATAL[[:space:]]*:[[:space:]]*0[[:space:]]*$' \
        "$LOG"

        if grep -Eq '(\*\* Error:|\*\* Fatal:)' "$LOG"
        then
            echo "Simulator error detected"
            exit 1
        fi

        if [ "$MODE" -ne 0 ]; then

            CHECKERS=$(grep -c CLOCK_CHECKER "$LOG" || true)

            if [ "$CHECKERS" -ne 4 ]; then
                echo "Clock checker count incorrect"
                exit 1
            fi

        fi

        RET=$(metric "$DUT" Retirement_Packets)
        FIELD=$(metric "$DUT" Field_Checks)
        EXPLICIT=$(metric "$DUT" Explicit_Checks)
        PROTOCOL=$(metric "$DUT" Protocol_Checks)
        TOTAL=$(metric "$DUT" Total_Checks)
        PASS=$(metric "$DUT" Passed)
        FAIL=$(metric "$DUT" Failed)
        HALT=$(metric "$DUT" Halt_Suppression)
        BYPASS=$(metric "$DUT" Bypass_Delivery)

        echo "$SEED,$PSEED,$MODE,$RET,$FIELD,$EXPLICIT,$PROTOCOL,$TOTAL,$PASS,$FAIL,$HALT,$BYPASS,Passed" >> "$SUMMARY"

        COUNT=$((COUNT+1))

        echo "Completed simulations: $COUNT"

    done

done

EXPECTED=$(((END-START+1)*5))

test "$COUNT" -eq "$EXPECTED"

echo "================================"
echo "Total simulations: $COUNT"
echo "Passed simulations: $COUNT"
echo "Failed simulations: 0"
echo "STAGE 7G.2 REGRESSION PASSED"
echo "================================"

