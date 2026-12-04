BEGIN {
    OFS=","

    print "Metric,Total_Bins,Covered_Bins,Missed_Bins,Coverage_Percent"
}

/^[[:space:]]*(Branches|Conditions|Expressions|Statements|Toggles)[[:space:]]+[0-9]+[[:space:]]/ {

    if ($2 ~ /^[0-9]+$/ &&
        $3 ~ /^[0-9]+$/ &&
        $4 ~ /^[0-9]+$/) {

        bins[$1]+=$2
        hits[$1]+=$3
        misses[$1]+=$4
    }
}

END {

    split("Statements Branches Conditions Expressions Toggles",
          order, " ")

    for (i=1; i<=5; i++) {

        metric=order[i]

        if (bins[metric] > 0) {

            printf "%s,%d,%d,%d,%.2f\n",
                metric,
                bins[metric],
                hits[metric],
                misses[metric],
                100.0*hits[metric]/bins[metric]
        }
    }
}
