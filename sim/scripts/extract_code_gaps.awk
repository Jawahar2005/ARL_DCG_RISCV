BEGIN {
    OFS=","

    print "Module,Metric,Total_Bins,Covered_Bins,Missed_Bins,Coverage"
}

/^=== Design Unit:/ {
    module=$NF

    sub(/^work_lp_cov\./, "", module)
}

/^[[:space:]]*(Branches|Conditions|Expressions|Statements|Toggles)[[:space:]]+[0-9]+[[:space:]]/ {

    if ($4 > 0 && module != "") {
        print module,$1,$2,$3,$4,$5
    }
}
