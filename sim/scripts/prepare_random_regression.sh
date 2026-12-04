#!/usr/bin/env bash

set -euo pipefail


# ==========================================
# Project configuration
# ==========================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

cd "$PROJECT_ROOT/sim"


START_SEED="${1:-2026}"

NUM_SEEDS="${2:-10}"

BLOCKS="${3:-200}"


RESULTS="../reports/uvm/results"

LOGS="../reports/uvm/logs"

HEX_DIR="../programs/hex"

ARCHIVE="../research/results/stage7c/multiseed"

MANIFEST="$RESULTS/random_regression_manifest.csv"

TEMP_MANIFEST="${MANIFEST}.tmp"


mkdir -p "$RESULTS" "$LOGS" "$HEX_DIR" "$ARCHIVE"


# ==========================================
# Validate arguments
# ==========================================

for value in "$START_SEED" "$NUM_SEEDS" "$BLOCKS"
do

    if ! [[ "$value" =~ ^[0-9]+$ ]]; then

        echo "ERROR: Arguments must be nonnegative integers"

        exit 1

    fi

done


if [ "$NUM_SEEDS" -lt 1 ]; then

    echo "ERROR: At least one seed is required"

    exit 1

fi


if [ "$BLOCKS" -lt 1 ] || [ "$BLOCKS" -gt 230 ]; then

    echo "ERROR: BLOCKS must be between 1 and 230"

    exit 1

fi


# ==========================================
# Utility functions
# ==========================================

get_metric()
{
    local file="$1"
    local key="$2"

    awk -F, -v key="$key" '
    $1 == key {
        gsub(/\r/, "", $2)
        print $2
        found++
    }
    END {
        if (found != 1)
            exit 1
    }' "$file"
}


require_metric()
{
    local file="$1"
    local key="$2"
    local expected="$3"
    local actual

    actual="$(get_metric "$file" "$key")"

    if ! awk -v a="$actual" -v b="$expected" \
        'BEGIN {exit !(a == b)}'
    then

        echo "METRIC FAILED: $key"
        echo "Expected: $expected"
        echo "Actual  : $actual"

        exit 1

    fi
}


# ==========================================
# Locate required packages
# ==========================================

ENCODER=$(grep -rl \
    'package rv32i_encoder_pkg' \
    ../verification --include="*.sv" | head -n 1)

REFERENCE=$(grep -rl \
    'package rv32i_reference_pkg' \
    ../verification/reference --include="*.sv" | head -n 1)


test -n "$ENCODER"

test -n "$REFERENCE"


echo "Encoder package: $ENCODER"

echo "Reference model: $REFERENCE"


# ==========================================
# Compile random program generator
# ==========================================

if [ ! -d work_stage7_gen ]; then

    vlib work_stage7_gen

fi


vlog -sv \
    -work work_stage7_gen \
    "$ENCODER" \
    ../verification/common/rv32i_random_instruction_pkg.sv \
    ../verification/common/rv32i_random_program_generator.sv \
    -l "$LOGS/multiseed_generator_compile.log"


# ==========================================
# Compile reference validator
# ==========================================

if [ ! -d work_stage7_ref ]; then

    vlib work_stage7_ref

fi


vlog -sv \
    -work work_stage7_ref \
    "$ENCODER" \
    "$REFERENCE" \
    ../verification/common/rv32i_random_instruction_pkg.sv \
    ../verification/reference/rv32i_random_program_validator.sv \
    -l "$LOGS/multiseed_reference_compile.log"


# ==========================================
# Initialize temporary manifest
# ==========================================

echo "Seed,Random_Blocks,Program_Instructions,Expected_Retirements,Expected_Field_Checks,Completion_PC,Final_PC,Instruction_Kinds,Branch_Taken,Branch_Not_Taken,Loads,Stores,Jumps,Reference_Checks,Reference_Passed,Reference_Failed,Reproducible,SHA256,Status" \
    > "$TEMP_MANIFEST"


TOTAL_RETIREMENTS=0

TOTAL_REFERENCE_CHECKS=0

TOTAL_FIELD_CHECKS=0


# ==========================================
# Multiseed generation loop
# ==========================================

for ((offset=0; offset<NUM_SEEDS; offset++))
do

    SEED=$((START_SEED + offset))

    BASE="rv32i_random_${SEED}"

    HEX="$HEX_DIR/${BASE}.hex"

    GEN_CSV="$RESULTS/${BASE}.csv"

    REF_CSV="$RESULTS/${BASE}_reference.csv"

    TRACE="$RESULTS/${BASE}_trace.csv"

    REGS="$RESULTS/${BASE}_registers.csv"

    MEM="$RESULTS/${BASE}_memory.csv"

    GEN_LOG="$LOGS/${BASE}_generator.log"

    REF_LOG="$LOGS/${BASE}_reference.log"

    REPEAT_LOG="$LOGS/${BASE}_repeat.log"

    SEED_ARCHIVE="$ARCHIVE/seed_${SEED}"


    mkdir -p "$SEED_ARCHIVE"


    echo "======================================"

    echo "PREPARING SEED $SEED"

    echo "======================================"


    # Remove stale outputs before execution.

    rm -f \
        "$HEX" \
        "$GEN_CSV" \
        "$REF_CSV" \
        "$TRACE" \
        "$REGS" \
        "$MEM"


    # --------------------------------------
    # Generate random program
    # --------------------------------------

    vsim -c \
        work_stage7_gen.rv32i_random_program_generator \
        -sv_seed "$SEED" \
        "+SEED=$SEED" \
        "+BLOCKS=$BLOCKS" \
        -onfinish stop \
        -l "$GEN_LOG" \
        -do "run -all; quit -f"


    grep -q \
        "RANDOM PROGRAM GENERATION PASSED" \
        "$GEN_LOG"


    test -s "$HEX"

    test -s "$GEN_CSV"

    test "$(wc -l < "$HEX")" -eq 1024


    require_metric "$GEN_CSV" "Seed" "$SEED"

    require_metric "$GEN_CSV" "Random_Blocks" "$BLOCKS"

    require_metric "$GEN_CSV" "Directed_Blocks" 37

    require_metric "$GEN_CSV" "Generated_Instruction_Kinds" 37

    require_metric "$GEN_CSV" "Total_Blocks" "$((BLOCKS+37))"

    require_metric "$GEN_CSV" "IMEM_Depth" 1024


    # Validate every generated instruction kind.

    awk -F, -v expected="$((BLOCKS+37))" '

    $1 ~ /^RAND_/ {

        kinds++

        hits += $2

        if ($2 < 1)
            errors++

    }

    END {

        if (kinds != 37)
            errors++

        if (hits != expected)
            errors++

        if (errors != 0)
            exit 1

    }' "$GEN_CSV"


    # --------------------------------------
    # Verify seed reproducibility
    # --------------------------------------

    cp "$HEX" "$SEED_ARCHIVE/original.hex"

    cp "$GEN_CSV" "$SEED_ARCHIVE/original_metadata.csv"


    rm -f "$HEX" "$GEN_CSV"


    vsim -c \
        work_stage7_gen.rv32i_random_program_generator \
        -sv_seed "$SEED" \
        "+SEED=$SEED" \
        "+BLOCKS=$BLOCKS" \
        -onfinish stop \
        -l "$REPEAT_LOG" \
        -do "run -all; quit -f"


    grep -q \
        "RANDOM PROGRAM GENERATION PASSED" \
        "$REPEAT_LOG"


    cmp "$HEX" "$SEED_ARCHIVE/original.hex"

    cmp "$GEN_CSV" "$SEED_ARCHIVE/original_metadata.csv"


    echo "Seed $SEED: REPRODUCIBILITY PASSED"


    # --------------------------------------
    # Execute reference model
    # --------------------------------------

    vsim -c \
        work_stage7_ref.rv32i_random_program_validator \
        "+SEED=$SEED" \
        -onfinish stop \
        -l "$REF_LOG" \
        -do "run -all; quit -f"


    grep -q \
        "RANDOM REFERENCE VALIDATION PASSED" \
        "$REF_LOG"


    test -s "$REF_CSV"

    test -s "$TRACE"

    test -s "$REGS"

    test -s "$MEM"


    # --------------------------------------
    # Read seed-dependent metrics
    # --------------------------------------

    N=$(get_metric "$REF_CSV" "Expected_Retirements")

    LENGTH=$(get_metric "$REF_CSV" "Program_Instructions")

    FIELDS=$(get_metric "$REF_CSV" "Expected_Field_Checks")

    PC=$(get_metric "$REF_CSV" "Completion_PC")

    FINAL_PC=$(get_metric "$REF_CSV" "Expected_Final_PC")

    KINDS=$(get_metric "$REF_CSV" "Executed_Instruction_Kinds")

    TAKEN=$(get_metric "$REF_CSV" "Branch_Taken")

    NOT_TAKEN=$(get_metric "$REF_CSV" "Branch_Not_Taken")

    LOADS=$(get_metric "$REF_CSV" "Loads")

    STORES=$(get_metric "$REF_CSV" "Stores")

    JUMPS=$(get_metric "$REF_CSV" "Jumps")

    CHECKS=$(get_metric "$REF_CSV" "Total_Checks")

    PASSED=$(get_metric "$REF_CSV" "Passed")

    FAILED=$(get_metric "$REF_CSV" "Failed")


    # --------------------------------------
    # Validate reference metadata
    # --------------------------------------

    test "$N" -gt 0

    test "$N" -lt "$LENGTH"

    test "$LENGTH" -le 1024

    test "$PC" -eq "$(((LENGTH-2)*4))"


    require_metric "$REF_CSV" "Seed" "$SEED"

    require_metric "$REF_CSV" "Completed" 1

    require_metric "$REF_CSV" "Reference_Fault" 0

    require_metric "$REF_CSV" "Executed_Instruction_Kinds" 37

    require_metric "$REF_CSV" "Instruction_Coverage" 100

    require_metric "$REF_CSV" "Expected_Field_Checks" "$((15*N))"

    require_metric "$REF_CSV" "Expected_Final_PC" "$((PC+4))"

    require_metric "$REF_CSV" "Total_Checks" "$((8*N+15))"

    require_metric "$REF_CSV" "Passed" "$CHECKS"

    require_metric "$REF_CSV" "Failed" 0


    require_metric "$GEN_CSV" "Program_Instructions" "$LENGTH"

    require_metric "$GEN_CSV" "Completion_PC" "$PC"


    # Validate executed instruction hit counts.

    awk -F, -v expected="$N" '

    $1 ~ /^RAND_/ {

        kinds++

        hits += $2

        if ($2 < 1)
            errors++

    }

    END {

        if (kinds != 37)
            errors++

        if (hits != expected)
            errors++

        if (errors != 0)
            exit 1

    }' "$REF_CSV"


    # --------------------------------------
    # Validate generated evidence files
    # --------------------------------------

    test "$(wc -l < "$TRACE")" -eq "$((N+1))"

    test "$(wc -l < "$REGS")" -eq 33

    test "$(wc -l < "$MEM")" -eq 1025


    # Check sequential retirement order.

    awk -F, '

    NR > 1 {

        if ($1 != 1 || $2 != NR-2)
            errors++

        if (NF != 15)
            errors++

    }

    END {

        if (errors != 0)
            exit 1

    }' "$TRACE"


    # --------------------------------------
    # Generate program checksum
    # --------------------------------------

    SHA=$(sha256sum "$HEX" | awk '{print $1}')


    # --------------------------------------
    # Archive seed-specific evidence
    # --------------------------------------

    cp \
        "$HEX" \
        "$GEN_CSV" \
        "$REF_CSV" \
        "$TRACE" \
        "$REGS" \
        "$MEM" \
        "$GEN_LOG" \
        "$REF_LOG" \
        "$REPEAT_LOG" \
        "$SEED_ARCHIVE/"


    sha256sum "$HEX" \
        > "$SEED_ARCHIVE/program_checksum.txt"


    # --------------------------------------
    # Append validated manifest entry
    # --------------------------------------

    echo "$SEED,$BLOCKS,$LENGTH,$N,$FIELDS,$PC,$FINAL_PC,$KINDS,$TAKEN,$NOT_TAKEN,$LOADS,$STORES,$JUMPS,$CHECKS,$PASSED,$FAILED,1,$SHA,Passed" \
        >> "$TEMP_MANIFEST"


    TOTAL_RETIREMENTS=$((TOTAL_RETIREMENTS + N))

    TOTAL_REFERENCE_CHECKS=$((TOTAL_REFERENCE_CHECKS + CHECKS))

    TOTAL_FIELD_CHECKS=$((TOTAL_FIELD_CHECKS + FIELDS))


    echo "--------------------------------------"

    echo "Seed                  : $SEED"

    echo "Program instructions  : $LENGTH"

    echo "Expected retirements  : $N"

    echo "Reference checks      : $CHECKS"

    echo "Instruction coverage  : $KINDS/37"

    echo "Reference failures    : $FAILED"

    echo "SEED $SEED PASSED"

    echo "--------------------------------------"

done


# ==========================================
# Validate distinct workloads
# ==========================================

UNIQUE_HASHES=$(awk -F, '
NR>1 {
    print $18
}' "$TEMP_MANIFEST" | sort -u | wc -l)


if [ "$UNIQUE_HASHES" -ne "$NUM_SEEDS" ]; then

    echo "ERROR: Duplicate random workloads detected"

    exit 1

fi


# Publish manifest only after complete success.

mv "$TEMP_MANIFEST" "$MANIFEST"


# ==========================================
# Archive consolidated results
# ==========================================

cp "$MANIFEST" "$ARCHIVE/"

cp "$LOGS/multiseed_generator_compile.log" "$ARCHIVE/"

cp "$LOGS/multiseed_reference_compile.log" "$ARCHIVE/"


SUMMARY="$RESULTS/random_regression_preparation_summary.csv"


cat > "$SUMMARY" <<SUMMARY_EOF
Metric,Value
Start_Seed,$START_SEED
Number_Of_Seeds,$NUM_SEEDS
Random_Blocks_Per_Seed,$BLOCKS
Total_Generated_Blocks,$((NUM_SEEDS*(BLOCKS+37)))
Unique_Programs,$UNIQUE_HASHES
Total_Reference_Retirements,$TOTAL_RETIREMENTS
Reference_Checks,$TOTAL_REFERENCE_CHECKS
Reference_Passed,$TOTAL_REFERENCE_CHECKS
Reference_Failed,0
Power_Modes,5
Planned_DUT_Runs,$((NUM_SEEDS*5))
Planned_DUT_Retirements,$((TOTAL_RETIREMENTS*5))
Planned_DUT_Field_Checks,$((TOTAL_FIELD_CHECKS*5))
Status,Passed
SUMMARY_EOF


cp "$SUMMARY" "$ARCHIVE/"


# ==========================================
# Final report
# ==========================================

echo "======================================"

echo " MULTISEED PREPARATION RESULTS"

echo "======================================"

echo "Seeds validated       : $NUM_SEEDS"

echo "Unique programs       : $UNIQUE_HASHES"

echo "Reference retirements : $TOTAL_RETIREMENTS"

echo "Reference checks      : $TOTAL_REFERENCE_CHECKS"

echo "Reference failures    : 0"

echo "Planned DUT runs      : $((NUM_SEEDS*5))"

echo "Planned field checks  : $((TOTAL_FIELD_CHECKS*5))"

echo "Manifest              : $MANIFEST"

echo "MULTISEED PREPARATION PASSED"

echo "======================================"
