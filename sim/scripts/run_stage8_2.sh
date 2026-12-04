#!/bin/bash

set -euo pipefail

START_SEED=${1:-2026}
END_SEED=${2:-2035}

source uvm_setup.sh

O="../reports/uvm/closure/code"
R="../reports/uvm/results"

mkdir -p "$O"/{logs,ucdb,results,waveforms}
mkdir -p "$O/before_code_coverage"

SUMMARY="$O/results/stage8_2_regression.csv"

echo "Seed,Power_Seed,Mode,Status" > "$SUMMARY"

TOTAL=0
PASSED=0
FAILED=0

for SEED in $(seq "$START_SEED" "$END_SEED")
do
    PSEED=$((SEED + 7000))

    for MODE in 0 1 2 3 4
    do
        TOTAL=$((TOTAL + 1))

        NAME="stage8_2_seed${SEED}_D${MODE}"

        if [ "$MODE" -eq 0 ]; then
            LIB="work_stage8_2_d0"
        else
            LIB="work_stage8_2"
        fi

        LOG="$O/logs/${NAME}.log"
        UCDB="$O/ucdb/${NAME}.ucdb"

        CSV="$R/uvm_stage7g2_seed${SEED}_D${MODE}.csv"
        REF="$R/rv32i_random_${SEED}_reference.csv"

        echo "======================================"
        echo "Running Seed=$SEED Mode=D$MODE"
        echo "Power Seed=$PSEED"
        echo "======================================"

        if [ -f "$CSV" ]; then
            cp -n "$CSV" "$O/before_code_coverage/"
        fi

        rm -f "$CSV" "$UCDB" "$LOG"

        STATUS="PASS"

        if ! vsim -c \
            -L "$LIB" \
            -L work_lp_cov \
            -L mtiUvm \
            -coverage \
            -onfinish stop \
            -voptargs=+acc \
            -sv_seed "$SEED" \
            -gMODE="$MODE" \
            -gPROGRAM_FILE="../programs/hex/rv32i_random_${SEED}.hex" \
            "$LIB.riscv_uvm_stage7g2_tb" \
            +PROGRAM_SEED="$SEED" \
            +POWER_SEED="$PSEED" \
            +POWER_OPERATIONS=100 \
            +UVM_VERBOSITY=UVM_MEDIUM \
            +UVM_NO_RELNOTES \
            -l "$LOG" \
            -wlf "$O/waveforms/${NAME}.wlf" \
            -do "run -all; coverage save $UCDB; quit -f" \
            > "$O/logs/${NAME}_console.log" 2>&1
        then
            STATUS="FAIL"
        fi

        if [ ! -s "$CSV" ] || [ ! -s "$UCDB" ]; then
            STATUS="FAIL"
        fi

        if [ "$STATUS" = "PASS" ]; then

            if ! awk -F, \
                -v seed="$SEED" \
                -v pseed="$PSEED" \
                -v mode="$MODE" \
                -f scripts/validate_stage7g2.awk \
                "$REF" "$CSV"
            then
                STATUS="FAIL"
            fi

            if ! grep -Eq \
                'UVM_ERROR[[:space:]]*:[[:space:]]*0[[:space:]]*$' \
                "$LOG"
            then
                STATUS="FAIL"
            fi

            if ! grep -Eq \
                'UVM_FATAL[[:space:]]*:[[:space:]]*0[[:space:]]*$' \
                "$LOG"
            then
                STATUS="FAIL"
            fi

            if grep -Eq \
                '\*\* (Error|Fatal)' "$LOG"
            then
                STATUS="FAIL"
            fi

            if grep -Eq \
                'Loading.*work_lp\.' "$LOG"
            then
                echo "ERROR: Original RTL library loaded"
                STATUS="FAIL"
            fi

            if [ "$MODE" -ne 0 ]; then

                CHECKERS=$(grep -c \
                    'CLOCK_CHECKER' "$LOG" || true)

                if [ "$CHECKERS" -ne 4 ]; then
                    STATUS="FAIL"
                fi

            fi

        fi

        if [ -f "$CSV" ]; then
            cp "$CSV" "$O/results/${NAME}.csv"
        fi

        if [ "$STATUS" = "PASS" ]; then

            vcover report -code bcesft "$UCDB" \
                > "$O/results/${NAME}_code_summary.txt"

            if ! grep -q 'work_lp_cov\.' \
                "$O/results/${NAME}_code_summary.txt"
            then
                STATUS="FAIL"
            fi

        fi

        echo "$SEED,$PSEED,D$MODE,$STATUS" >> "$SUMMARY"

        if [ "$STATUS" = "PASS" ]; then
            PASSED=$((PASSED + 1))
            echo "$NAME PASSED"
        else
            FAILED=$((FAILED + 1))
            echo "$NAME FAILED"
            echo "Inspect: $LOG"
            exit 1
        fi

    done
done

echo "======================================"
echo "STAGE 8.2 CODE COVERAGE REGRESSION"
echo "Total simulations : $TOTAL"
echo "Passed            : $PASSED"
echo "Failed            : $FAILED"
echo "======================================"

