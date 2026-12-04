#!/bin/bash

set -euo pipefail

O="../reports/uvm/closure/code"

mkdir -p "$O/per_mode"

SUMMARY="$O/per_mode/mode_summary.csv"

echo "Mode,UCDB_Count,Overall_Coverage" > "$SUMMARY"

for MODE in 0 1 2 3 4
do

    echo "Processing D$MODE"

    FILES=()

    for SEED in $(seq 2026 2035)
    do
        FILE="$O/ucdb/stage8_2_seed${SEED}_D${MODE}.ucdb"

        if [ ! -s "$FILE" ]; then
            echo "Missing UCDB: $FILE"
            exit 1
        fi

        FILES+=("$FILE")
    done

    MERGED="$O/per_mode/D${MODE}_merged.ucdb"

    rm -f "$MERGED"

    vcover merge "$MERGED" "${FILES[@]}"

    vcover report -code bcesft \
        "$MERGED" \
        > "$O/per_mode/D${MODE}_summary.txt"

    vcover report -details -code bcesft \
        "$MERGED" \
        > "$O/per_mode/D${MODE}_details.txt"

    awk -f scripts/summarize_code_coverage.awk \
        "$O/per_mode/D${MODE}_summary.txt" \
        > "$O/per_mode/D${MODE}_metrics.csv"

    COVERAGE=$(awk '
        /Total Coverage By Instance/ {
            gsub(/%/, "", $NF)
            print $NF
        }
    ' "$O/per_mode/D${MODE}_summary.txt")

    if [ -z "$COVERAGE" ]; then
        echo "Coverage extraction failed"
        exit 1
    fi

    echo "D$MODE,${#FILES[@]},$COVERAGE" \
        >> "$SUMMARY"

done

echo "PER-MODE COVERAGE COLLECTION COMPLETED"

cat "$SUMMARY"

