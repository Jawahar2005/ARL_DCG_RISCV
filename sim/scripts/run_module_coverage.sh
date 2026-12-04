#!/bin/bash

set -eo pipefail

cd "$(dirname "$0")/.."

source uvm_setup.sh

O="../reports/uvm/closure/code/modules"

mkdir -p "$O"/{logs,ucdb,results,waveforms}

if [ ! -d work_module_cov ]; then
    vlib work_module_cov
fi

vmap work_module_cov work_module_cov

MODULES=(
    hazard_unit
    instruction_memory
    alu_control
    branch_unit
    alu
    data_memory
    adaptive_pmu
    control_unit
)

SUMMARY="$O/results/module_regression.csv"

echo "Module,Status,Instance_Coverage" > "$SUMMARY"

TOTAL=0
COMPLETED=0
FAILED=0

for MODULE in "${MODULES[@]}"
do

    TOTAL=$((TOTAL + 1))

    TB="${MODULE}_tb"
    TB_FILE="../verification/tb/${TB}.sv"

    LOG="$O/logs/${MODULE}.log"
    UCDB="$O/ucdb/${MODULE}.ucdb"

    echo "======================================"
    echo "MODULE: $MODULE"
    echo "======================================"

    if [ ! -f "$TB_FILE" ]; then
        echo "Missing testbench: $TB_FILE"
        exit 1
    fi

    rm -f "$UCDB" "$LOG"

    if ! vlog -sv \
        -work work_module_cov \
        -L work_lp_cov \
        "$TB_FILE" \
        -l "$O/logs/${MODULE}_compile.log"
    then
        echo "$MODULE,COMPILE_FAIL,NA" >> "$SUMMARY"
        exit 1
    fi

    if ! vsim -c \
        -L work_module_cov \
        -L work_lp_cov \
        -coverage \
        -onfinish stop \
        -voptargs=+acc \
        "work_module_cov.${TB}" \
        -l "$LOG" \
        -wlf "$O/waveforms/${MODULE}.wlf" \
        -do "run -all; coverage save $UCDB; quit -f"
    then
        echo "$MODULE,SIMULATION_FAIL,NA" >> "$SUMMARY"
        exit 1
    fi

    if [ ! -s "$UCDB" ]; then
        echo "$MODULE,UCDB_FAIL,NA" >> "$SUMMARY"
        exit 1
    fi

    if grep -Eq '\*\* (Error|Fatal)' "$LOG"; then
        echo "$MODULE,VERIFICATION_FAIL,NA" >> "$SUMMARY"
        FAILED=$((FAILED + 1))
        exit 1
    fi

    if grep -Eq 'Loading.*work_lp\.' "$LOG"; then
        echo "$MODULE,WRONG_LIBRARY,NA" >> "$SUMMARY"
        exit 1
    fi

    vcover report -code bcesft \
        "$UCDB" \
        > "$O/results/${MODULE}_summary.txt"

    vcover report -details -code bcesft \
        "$UCDB" \
        > "$O/results/${MODULE}_details.txt"

    if ! grep -q 'work_lp_cov\.' \
        "$O/results/${MODULE}_summary.txt"
    then
        echo "$MODULE,COVERAGE_LIBRARY_FAIL,NA" >> "$SUMMARY"
        exit 1
    fi

    COVERAGE=$(awk '
        /Total Coverage By Instance/ {
            gsub(/%/, "", $NF)
            print $NF
        }
    ' "$O/results/${MODULE}_summary.txt")

    if [ -z "$COVERAGE" ]; then
        echo "$MODULE,REPORT_FAIL,NA" >> "$SUMMARY"
        exit 1
    fi

    echo "$MODULE,COMPLETED,$COVERAGE" >> "$SUMMARY"

    COMPLETED=$((COMPLETED + 1))

    echo "$MODULE COMPLETED"
    echo "Instance coverage: $COVERAGE%"

done

echo "======================================"
echo "MODULE COVERAGE REGRESSION SUMMARY"
echo "Total modules : $TOTAL"
echo "Completed     : $COMPLETED"
echo "Failed        : $FAILED"
echo "======================================"

cat "$SUMMARY"

