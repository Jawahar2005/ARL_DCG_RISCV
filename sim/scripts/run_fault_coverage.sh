#!/bin/bash

set -euo pipefail

TB_FILE=${1:?Provide testbench file}
TB_TOP=${2:?Provide testbench module name}
MODE_PARAM=${3:?Provide power-mode parameter name}

source uvm_setup.sh

O="../reports/uvm/closure/code/fault"

mkdir -p "$O"/{logs,ucdb,results,waveforms}

if [ ! -f "$TB_FILE" ]; then
    echo "ERROR: Testbench not found: $TB_FILE"
    exit 1
fi

if [ ! -d work_fault_cov ]; then
    vlib work_fault_cov
fi

vmap work_fault_cov work_fault_cov

vlog -sv \
    -work work_fault_cov \
    -L work_lp_cov \
    "$TB_FILE" \
    -l "$O/logs/compile.log"

SUMMARY="$O/results/fault_regression.csv"

echo "Mode,Simulation_Status" > "$SUMMARY"

for MODE in 0 1 2 3 4
do

    NAME="fault_cov_D${MODE}"

    LOG="$O/logs/${NAME}.log"
    UCDB="$O/ucdb/${NAME}.ucdb"

    rm -f "$LOG" "$UCDB"

    echo "Running fault coverage D$MODE"

    if ! vsim -c \
        -L work_fault_cov \
        -L work_lp_cov \
        -coverage \
        -onfinish stop \
        -voptargs=+acc \
        "-g${MODE_PARAM}=${MODE}" \
        "work_fault_cov.${TB_TOP}" \
        -l "$LOG" \
        -wlf "$O/waveforms/${NAME}.wlf" \
        -do "run -all; coverage save $UCDB; quit -f"
    then
        echo "D$MODE,FAIL" >> "$SUMMARY"
        exit 1
    fi

    if [ ! -s "$UCDB" ]; then
        echo "ERROR: Missing coverage database"
        echo "D$MODE,FAIL" >> "$SUMMARY"
        exit 1
    fi

    if grep -Eq '\*\* (Error|Fatal)' "$LOG"; then
        echo "ERROR: Simulation errors detected"
        echo "D$MODE,FAIL" >> "$SUMMARY"
        exit 1
    fi

    if grep -Eq 'Loading.*work_lp\.' "$LOG"; then
        echo "ERROR: Uninstrumented RTL loaded"
        echo "D$MODE,FAIL" >> "$SUMMARY"
        exit 1
    fi

    vcover report -code bcesft "$UCDB" \
        > "$O/results/${NAME}_summary.txt"

    if ! grep -q 'work_lp_cov\.' \
        "$O/results/${NAME}_summary.txt"
    then
        echo "ERROR: Instrumented RTL not found"
        echo "D$MODE,FAIL" >> "$SUMMARY"
        exit 1
    fi

    echo "D$MODE,COMPLETED" >> "$SUMMARY"

done

echo "FAULT COVERAGE SIMULATIONS COMPLETED"
echo "Check testbench pass markers before accepting UCDBs"

cat "$SUMMARY"

