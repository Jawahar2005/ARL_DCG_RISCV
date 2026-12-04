#!/bin/bash

set -eo pipefail

cd "$(dirname "$0")/.."

source uvm_setup.sh

C="../reports/uvm/coverage"
O="../reports/uvm/closure/functional"

mkdir -p "$O"

shopt -s nullglob

for MODE in 0 1 2 3 4
do

    FILES=("$C"/uvm_stage7g2_seed*_D${MODE}.ucdb)

    echo "D$MODE databases: ${#FILES[@]}"

    if [ "${#FILES[@]}" -ne 10 ]; then
        echo "ERROR: Expected 10 databases for D$MODE"
        exit 1
    fi

    rm -f "$O/stage7g2_D${MODE}_merged.ucdb"

    vcover merge \
    "$O/stage7g2_D${MODE}_merged.ucdb" \
    "${FILES[@]}"

    vcover report -details -cvg \
    "$O/stage7g2_D${MODE}_merged.ucdb" \
    > "$O/stage7g2_D${MODE}_coverage.txt"

    echo "D$MODE COVERAGE REPORT GENERATED"

done

echo "ALL FIVE MODE COVERAGE REPORTS GENERATED"

