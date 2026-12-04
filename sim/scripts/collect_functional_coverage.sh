#!/bin/bash

set -eo pipefail

cd "$(dirname "$0")/.."

source uvm_setup.sh

C="../reports/uvm/coverage"
O="../reports/uvm/closure/functional"

mkdir -p "$O"

echo "Campaign,Database_Count,Status" \
> "$O/coverage_campaigns.csv"

collect_campaign() {

    local NAME="$1"
    local PATTERN="$2"
    local FILES=()

    while IFS= read -r FILE
    do
        FILES+=("$FILE")
    done < <(
        find "$C" -maxdepth 1 -type f \
        -name "$PATTERN" | sort
    )

    local COUNT="${#FILES[@]}"

    echo "================================"
    echo "Campaign: $NAME"
    echo "Databases: $COUNT"

    if [ "$COUNT" -eq 0 ]; then

        echo "$NAME,0,MISSING" \
        >> "$O/coverage_campaigns.csv"

        return 0

    fi

    printf '%s\n' "${FILES[@]}" \
    > "$O/${NAME}_inputs.txt"

    rm -f "$O/${NAME}_merged.ucdb"

    if [ "$COUNT" -eq 1 ]; then

        cp "${FILES[0]}" "$O/${NAME}_merged.ucdb"

    else

        vcover merge \
        "$O/${NAME}_merged.ucdb" \
        "${FILES[@]}"

    fi

    vcover report -details -cvg \
    "$O/${NAME}_merged.ucdb" \
    > "$O/${NAME}_coverage.txt"

    test -s "$O/${NAME}_coverage.txt"

    echo "$NAME,$COUNT,REPORT_GENERATED" \
    >> "$O/coverage_campaigns.csv"

}

collect_campaign stage5 'uvm_stage5_D?.ucdb'
collect_campaign stage6 'uvm_stage6_D?.ucdb'
collect_campaign stage7a 'uvm_stage7a_D?.ucdb'
collect_campaign stage7b 'uvm_stage7b_D?.ucdb'
collect_campaign stage7d2 'uvm_stage7d2_D?.ucdb'
collect_campaign stage7d3 'uvm_stage7d3_D?.ucdb'
collect_campaign stage7e4 'uvm_stage7e4_D?.ucdb'

collect_campaign stage7g1 'uvm_stage7g1_seed*_D?.ucdb'
collect_campaign stage7g2 'uvm_stage7g2_seed*_D?.ucdb'

echo "================================"
echo "FUNCTIONAL COVERAGE COLLECTION COMPLETED"

cat "$O/coverage_campaigns.csv"

