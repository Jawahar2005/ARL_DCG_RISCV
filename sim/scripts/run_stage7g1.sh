#!/bin/bash

set -eo pipefail

cd "$(dirname "$0")/.."

source uvm_setup.sh

START_SEED="${1:-2026}"
END_SEED="${2:-2035}"

ROOT="../reports/uvm"
RESULTS="$ROOT/results"
LOGS="$ROOT/logs"
COVERAGE="$ROOT/coverage"
WAVES="$ROOT/waveforms"

mkdir -p "$RESULTS" "$LOGS" "$COVERAGE" "$WAVES"

SUMMARY="$RESULTS/uvm_stage7g1_regression.csv"

echo "Seed,Power_Mode,Retirements,Field_Checks,Explicit_Checks,Total_Checks,Passed,Failed,Instruction_Coverage,Execution_Coverage,Status" > "$SUMMARY"

TOTAL_RUNS=0
PASSED_RUNS=0
FAILED_RUNS=0

get_metric() {

    awk -F, -v key="$2" '
    $1==key {
        gsub(/\r/,"",$2)
        print $2
    }' "$1"

}

record_failure() {

    echo "$SEED,$MODE,0,0,0,0,0,0,0,0,Failed" >> "$SUMMARY"

    FAILED_RUNS=$((FAILED_RUNS+1))

    echo "REGRESSION FAILED: Seed=$SEED Mode=D$MODE"

}

for SEED in $(seq "$START_SEED" "$END_SEED")
do

    HEX="../programs/hex/rv32i_random_${SEED}.hex"

    REF="$RESULTS/rv32i_random_${SEED}_reference.csv"

    test -s "$HEX"
    test -s "$REF"

    for MODE in 0 1 2 3 4
    do

        TOTAL_RUNS=$((TOTAL_RUNS+1))

        echo "======================================"
        echo "Run $TOTAL_RUNS"
        echo "Seed: $SEED"
        echo "Power Mode: D$MODE"
        echo "======================================"

        LIB="work_stage7g1"

        if [ "$MODE" -eq 0 ]; then
            LIB="work_stage7g1_d0"
        fi

        NAME="uvm_stage7g1_seed${SEED}_D${MODE}"

        F2="$RESULTS/uvm_stage7f2_seed${SEED}_D${MODE}.csv"

        F3="$RESULTS/uvm_stage7f3_seed${SEED}_D${MODE}.csv"

        DIST="$RESULTS/uvm_stage7f3_seed${SEED}_D${MODE}_distribution.csv"

        DUT="$RESULTS/${NAME}.csv"

        LOG="$LOGS/${NAME}.log"

        UCDB="$COVERAGE/${NAME}.ucdb"

        WLF="$WAVES/${NAME}.wlf"

        # Preserve previous Stage 7F evidence.

        for FILE in "$F2" "$F3" "$DIST"
        do
            if [ -f "$FILE" ]; then
                cp -n "$FILE" "${FILE}.before_stage7g1"
            fi
        done

        # Remove stale results.

        rm -f "$F2" "$F3" "$DIST" "$DUT"
        rm -f "$LOG" "$UCDB" "$WLF"

        if ! vsim -c \
            -L "$LIB" \
            -L work_lp \
            -L mtiUvm \
            -coverage \
            -onfinish stop \
            -voptargs=+acc \
            -sv_seed "$SEED" \
            -gMODE="$MODE" \
            -gPROGRAM_FILE="$HEX" \
            "${LIB}.riscv_uvm_stage7f3_tb" \
            +PROGRAM_SEED="$SEED" \
            +UVM_VERBOSITY=UVM_MEDIUM \
            +UVM_NO_RELNOTES \
            -l "$LOG" \
            -wlf "$WLF" \
            -do "log -r /*; run -all; coverage save $UCDB; quit -f"
        then

            record_failure
            exit 1

        fi

        if [ ! -s "$F2" ] ||
           [ ! -s "$F3" ] ||
           [ ! -s "$DIST" ] ||
           [ ! -s "$UCDB" ]
        then

            record_failure
            exit 1

        fi

        cp "$F3" "$DUT"

        cp "$F2" "$RESULTS/${NAME}_activity.csv"

        cp "$DIST" "$RESULTS/${NAME}_distribution.csv"

        if ! awk -F, \
            -v seed="$SEED" \
            -v mode="$MODE" \
            -f scripts/validate_stage7g1.awk \
            "$REF" "$DUT"
        then

            record_failure
            exit 1

        fi

        if ! grep -q \
            "UVM STAGE 7F.3 VERIFICATION PASSED" "$LOG"
        then

            record_failure
            exit 1

        fi

        if ! grep -Eq \
            'UVM_ERROR[[:space:]]*:[[:space:]]*0[[:space:]]*$' "$LOG"
        then

            record_failure
            exit 1

        fi

        if ! grep -Eq \
            'UVM_FATAL[[:space:]]*:[[:space:]]*0[[:space:]]*$' "$LOG"
        then

            record_failure
            exit 1

        fi

        if grep -Eq '(\*\* Error:|\*\* Fatal:)' "$LOG"
        then

            record_failure
            exit 1

        fi

        if [ "$MODE" -ne 0 ]; then

            CHECKERS=$(grep -c "CLOCK_CHECKER" "$LOG" || true)

            if [ "$CHECKERS" -ne 4 ]; then

                echo "Unexpected clock checker count: $CHECKERS"

                record_failure
                exit 1

            fi

        fi

        RETIRED=$(get_metric "$DUT" Retirement_Packets)

        FIELDS=$(get_metric "$DUT" Field_Checks)

        EXPLICIT=$(get_metric "$DUT" Explicit_Checks)

        CHECKS=$(get_metric "$DUT" Total_Checks)

        PASSED=$(get_metric "$DUT" Passed)

        FAILED=$(get_metric "$DUT" Failed)

        ICOV=$(get_metric "$DUT" Instruction_Coverage)

        ECOV=$(get_metric "$DUT" Execution_Event_Coverage)

        echo "$SEED,$MODE,$RETIRED,$FIELDS,$EXPLICIT,$CHECKS,$PASSED,$FAILED,$ICOV,$ECOV,Passed" >> "$SUMMARY"

        PASSED_RUNS=$((PASSED_RUNS+1))

        echo "Seed $SEED D$MODE: PASSED"

    done

done

echo "======================================"
echo "REGRESSION EXECUTION SUMMARY"
echo "Total simulations  : $TOTAL_RUNS"
echo "Passed simulations : $PASSED_RUNS"
echo "Failed simulations : $FAILED_RUNS"
echo "======================================"

if [ "$FAILED_RUNS" -ne 0 ]; then
    exit 1
fi

echo "STAGE 7G.1 REGRESSION EXECUTION PASSED"

